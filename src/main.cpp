// Shows the gauge pages full screen on the small monitor, and keeps them there:
// hidden while that monitor is unplugged, back when it returns, and on top of
// the lock screen while the session is locked.

#include <QAction>
#include <QApplication>
#include <QCommandLineParser>
#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDir>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QScreen>
#include <QThread>
#include <QTimer>
#include <QUrl>
#include <qpa/qplatformnativeinterface.h>

#include <KGlobalAccel>
#include <LayerShellQt/Window>

#include "lockscreen-overlay-client.h"

using Layer = LayerShellQt::Window;

// Anything up to this many pixels counts as "the small monitor". Without the
// limit, plugging in an ordinary second monitor would get it covered in gauges.
constexpr int kSmallScreenPixels = 1024 * 768;
// How long --only-if-connected waits for a monitor that is slow to wake at login.
constexpr int kLoginGraceMs = 10000;
// Monitors come and go in several steps; act once things settle.
constexpr int kSettleMs = 500;
constexpr int kPages = 3;

const QString kService = QStringLiteral("local.gaugescreen");
const QString kPath = QStringLiteral("/GaugeScreen");
const QString kInterface = QStringLiteral("local.gaugescreen1");

static int pixelCount(const QScreen *screen)
{
    return screen->size().width() * screen->size().height();
}

static QScreen *findSmallScreen(const QString &wantedName)
{
    QScreen *best = nullptr;
    const auto screens = QGuiApplication::screens();
    for (QScreen *screen : screens) {
        if (!wantedName.isEmpty()) {
            if (screen->name() == wantedName) {
                return screen;
            }
        } else if (pixelCount(screen) > 0 && pixelCount(screen) <= kSmallScreenPixels
                   && (!best || pixelCount(screen) < pixelCount(best))) {
            best = screen;
        }
    }
    return best;
}

// KWin's "keep this window visible while locked" protocol.
class LockScreenOverlay
{
public:
    // Must be called after show() and before the window's first frame.
    void allow(QWindow *window)
    {
        if (!m_bound) {
            bind();
        }
        auto *surface = static_cast<wl_surface *>(QGuiApplication::platformNativeInterface()->nativeResourceForWindow("surface", window));
        if (m_overlay && surface) {
            kde_lockscreen_overlay_v1_allow(m_overlay, surface);
        } else {
            qWarning("The compositor cannot show the gauges on the lock screen.");
        }
    }

private:
    void bind()
    {
        m_bound = true;
        auto *wayland = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
        if (!wayland) {
            return;
        }
        // A private queue, so this round trip cannot run Qt's own handlers.
        wl_display *display = wayland->display();
        wl_event_queue *queue = wl_display_create_queue(display);
        auto *wrapper = static_cast<wl_display *>(wl_proxy_create_wrapper(display));
        wl_proxy_set_queue(reinterpret_cast<wl_proxy *>(wrapper), queue);
        wl_registry *registry = wl_display_get_registry(wrapper);
        wl_proxy_wrapper_destroy(wrapper);
        static const wl_registry_listener listener = {
            [](void *data, wl_registry *registry, uint32_t name, const char *interface, uint32_t) {
                if (qstrcmp(interface, kde_lockscreen_overlay_v1_interface.name) == 0) {
                    static_cast<LockScreenOverlay *>(data)->m_overlay = static_cast<kde_lockscreen_overlay_v1 *>(
                        wl_registry_bind(registry, name, &kde_lockscreen_overlay_v1_interface, 1));
                }
            },
            [](void *, wl_registry *, uint32_t) {},
        };
        wl_registry_add_listener(registry, &listener, this);
        wl_display_roundtrip_queue(display, queue);
        if (m_overlay) {
            wl_proxy_set_queue(reinterpret_cast<wl_proxy *>(m_overlay), nullptr);
        }
        wl_registry_destroy(registry);
        wl_event_queue_destroy(queue);
    }

    bool m_bound = false;
    kde_lockscreen_overlay_v1 *m_overlay = nullptr;
};

// What the QML sees as "app": the current page, and whether the screen is locked.
class Pages : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int page READ page NOTIFY pageChanged)
    Q_PROPERTY(bool locked READ locked NOTIFY lockedChanged)

public:
    int page() const { return m_page; }
    bool locked() const { return m_locked; }

    void setLocked(bool locked)
    {
        if (locked != m_locked) {
            m_locked = locked;
            Q_EMIT lockedChanged();
        }
    }

    void setPage(int page)
    {
        if (page >= 1 && page <= kPages && page != m_page) {
            m_page = page;
            Q_EMIT pageChanged();
        }
    }

    // After the last page comes the first again.
    void nextPage() { setPage(m_page % kPages + 1); }

Q_SIGNALS:
    void pageChanged();
    void lockedChanged();
    void actRequested(const QString &name); // asks the mascot to do something

private:
    int m_page = 1;
    bool m_locked = false;
};

// Puts the window on the right monitor, above the right things.
class Placer : public QObject
{
    Q_OBJECT

public:
    Placer(QQuickWindow *window, Pages *pages, const QString &wanted)
        : m_window(window)
        , m_pages(pages)
        , m_wanted(wanted)
    {
        auto *layer = Layer::get(window);
        layer->setScope(QStringLiteral("gauge-screen"));
        layer->setAnchors(Layer::Anchors(Layer::AnchorTop | Layer::AnchorBottom | Layer::AnchorLeft | Layer::AnchorRight));
        layer->setExclusiveZone(-1);
        layer->setKeyboardInteractivity(Layer::KeyboardInteractivityNone);
        layer->setCloseOnDismissed(false);

        m_settle.setSingleShot(true);
        m_settle.setInterval(kSettleMs);
        connect(&m_settle, &QTimer::timeout, this, &Placer::place);
        connect(qGuiApp, &QGuiApplication::screenAdded, this, [this] { m_settle.start(); });
        connect(qGuiApp, &QGuiApplication::screenRemoved, this, [this](QScreen *screen) {
            if (screen == m_screen) {
                unmap(); // at once, so it never lands on the laptop screen
            }
            m_settle.start();
        });

        auto bus = QDBusConnection::sessionBus();
        const QString service = QStringLiteral("org.freedesktop.ScreenSaver");
        const QString path = QStringLiteral("/org/freedesktop/ScreenSaver");
        bus.connect(service, path, service, QStringLiteral("ActiveChanged"), this, SLOT(setLocked(bool)));
        auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(QDBusMessage::createMethodCall(service, path, service, QStringLiteral("GetActive"))), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
            const QDBusPendingReply<bool> reply = *watcher;
            if (reply.isValid() && reply.value()) {
                setLocked(true);
            }
            watcher->deleteLater();
        });
    }

    bool connected() const { return m_screen; }

    void place()
    {
        QScreen *target = findSmallScreen(m_wanted);
        if (!target) {
            unmap();
        } else if (target != m_screen || !m_window->isVisible()) {
            map(target);
        }
    }

Q_SIGNALS:
    void connectedChanged();

private Q_SLOTS:
    void setLocked(bool locked)
    {
        if (locked == m_locked) {
            return;
        }
        m_locked = locked;
        m_pages->setLocked(locked);
        if (!m_screen) {
            return;
        }
        if (locked) {
            // The lock screen was put on top just now. Showing the window again
            // places it above that.
            map(m_screen);
        }
    }

private:
    void map(QScreen *screen)
    {
        m_window->hide();
        // Above Plasma's panels: Plasma ties those to a screen number, not to a
        // monitor, so the laptop's panels land here when this is screen number 1.
        Layer::get(m_window)->setLayer(Layer::LayerOverlay);
        Layer::get(m_window)->setScreen(screen);
        m_window->setScreen(screen);
        m_window->resize(screen->size());
        m_window->show();
        m_overlay.allow(m_window);
        setScreen(screen);
    }

    void unmap()
    {
        m_window->hide();
        setScreen(nullptr);
    }

    void setScreen(QScreen *screen)
    {
        const bool changed = bool(screen) != bool(m_screen);
        m_screen = screen;
        if (changed) {
            Q_EMIT connectedChanged();
        }
    }

    QQuickWindow *const m_window;
    Pages *const m_pages;
    const QString m_wanted;
    QScreen *m_screen = nullptr;
    bool m_locked = false;
    QTimer m_settle;
    LockScreenOverlay m_overlay;
};

// The D-Bus side, used by the tray widget.
class Bus : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "local.gaugescreen1")
    Q_PROPERTY(int Page READ page)
    Q_PROPERTY(bool Connected READ connected)

public:
    Bus(Pages *pages, Placer *placer)
        : QDBusAbstractAdaptor(pages)
        , m_pages(pages)
        , m_placer(placer)
    {
        connect(pages, &Pages::pageChanged, this, [this] { announce(QStringLiteral("Page"), page()); });
        connect(placer, &Placer::connectedChanged, this, [this] { announce(QStringLiteral("Connected"), connected()); });
    }

    int page() const { return m_pages->page(); }
    bool connected() const { return m_placer->connected(); }

public Q_SLOTS:
    void ShowPage(int page) { m_pages->setPage(page); }
    void Act(const QString &name) { Q_EMIT m_pages->actRequested(name); }
    void Quit() { QCoreApplication::quit(); }

private:
    void announce(const QString &property, const QVariant &value)
    {
        auto message = QDBusMessage::createSignal(kPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged"));
        message << kInterface << QVariantMap{{property, value}} << QStringList();
        QDBusConnection::sessionBus().send(message);
    }

    Pages *const m_pages;
    Placer *const m_placer;
};

int main(int argc, char **argv)
{
    qputenv("QML_XHR_ALLOW_FILE_READ", "1"); // the Claude usage file

    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("gauge-screen"));
    app.setApplicationDisplayName(QStringLiteral("Gauge Screen"));
    app.setDesktopFileName(QStringLiteral("local.gaugescreen"));
    app.setQuitOnLastWindowClosed(false); // hiding the window must not quit

    QCommandLineParser parser;
    parser.addHelpOption();
    const QCommandLineOption screenOption(QStringLiteral("screen"), QStringLiteral("Use this monitor (e.g. DP-3) instead of the smallest one."), QStringLiteral("name"));
    const QCommandLineOption pageOption(QStringLiteral("page"), QStringLiteral("Show this page, also if already running."), QStringLiteral("number"));
    const QCommandLineOption grabOption(QStringLiteral("grab"), QStringLiteral("Save a picture of the window after 3 seconds, then quit."), QStringLiteral("file"));
    const QCommandLineOption onlyOption(QStringLiteral("only-if-connected"), QStringLiteral("Quit if the small monitor is not connected (used at login)."));
    const QCommandLineOption syncyardOption(QStringLiteral("syncyard-port"), QStringLiteral("Follow the server on this port, instead of looking for one on Syncyard's runtime ports (9931 llama.cpp, 9932 Basalt)."), QStringLiteral("port"), QStringLiteral("0"));
    parser.addOptions({screenOption, pageOption, grabOption, onlyOption, syncyardOption});
    parser.process(app);

    const bool grabbing = parser.isSet(grabOption);
    auto bus = QDBusConnection::sessionBus();
    if (!grabbing && !bus.registerService(kService)) {
        if (parser.isSet(pageOption)) {
            auto call = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("ShowPage"));
            call << parser.value(pageOption).toInt();
            bus.call(call);
        }
        return 0;
    }

    Pages pages;
    pages.setPage(parser.value(pageOption).toInt());

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("app"), &pages);
    engine.rootContext()->setContextProperty(QStringLiteral("coreCount"), QThread::idealThreadCount());
    engine.rootContext()->setContextProperty(QStringLiteral("syncyardPort"), parser.value(syncyardOption).toInt());
    engine.rootContext()->setContextProperty(QStringLiteral("usageFile"), QUrl::fromLocalFile(QDir::homePath() + QStringLiteral("/.cache/claude-usage/usage.json")));
    engine.load(QUrl::fromLocalFile(QStringLiteral(QML_DIR "/Main.qml")));
    auto *window = engine.rootObjects().isEmpty() ? nullptr : qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    if (!window) {
        return 1;
    }

    if (grabbing) {
        window->show();
        const QString file = parser.value(grabOption);
        QTimer::singleShot(3000, window, [window, file] {
            QCoreApplication::exit(window->grabWindow().save(file) ? 0 : 1);
        });
        return app.exec();
    }

    Placer placer(window, &pages, parser.value(screenOption));
    new Bus(&pages, &placer);
    bus.registerObject(kPath, &pages, QDBusConnection::ExportAdaptors);

    QAction switchPage(QStringLiteral("Next page"));
    switchPage.setObjectName(QStringLiteral("switch-page"));
    switchPage.setAutoRepeat(false); // holding the keys must not race through the pages
    KGlobalAccel::setGlobalShortcut(&switchPage, QKeySequence(Qt::META | Qt::Key_G));
    QObject::connect(&switchPage, &QAction::triggered, &pages, [&] {
        if (placer.connected()) {
            pages.nextPage();
        }
    });

    placer.place();
    if (parser.isSet(onlyOption)) {
        QTimer::singleShot(kLoginGraceMs, &placer, [&] {
            if (!placer.connected()) {
                app.quit();
            }
        });
    }
    return app.exec();
}

#include "main.moc"
