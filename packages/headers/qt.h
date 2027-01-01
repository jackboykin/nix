// What the files of a library or program can see of Qt, to be read once for all of them. A part is in sight by its
// short names only if it is linked
#if __has_include(<QObject>)
#include <QtCore/QtCore>
#endif
#if __has_include(<QDBusMessage>)
#include <QtDBus/QtDBus>
#endif
#if __has_include(<QTcpSocket>)
#include <QtNetwork/QtNetwork>
#endif
#if __has_include(<QQmlEngine>)
#include <QtQml/QtQml>
#endif
#if !__has_include(<epoxy/gl.h>) // it wants to be read before any other OpenGL, and these bring one
#if __has_include(<QWindow>)
#include <QtGui/QtGui>
#endif
#if __has_include(<QWidget>)
#include <QtWidgets/QtWidgets>
#endif
#if __has_include(<QQuickItem>)
#include <QtQuick/QtQuick>
#endif
#endif
