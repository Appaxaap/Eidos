// Eidos colour picker: Qt's own colour dialog (what kdialog --getcolor shows),
// but its "Custom colors" boxes are kept between runs. Qt 6 stopped saving
// them, so this loads them from a file on start and writes them back on close.
//
// Usage: eidos-colour-picker [--title TEXT] [--default #rrggbb]
// Prints the chosen colour as #rrggbb and exits 0; Cancel prints nothing
// and exits 1, like kdialog.
// Custom colours: $XDG_STATE_HOME/eidos/custom-colours (one #aarrggbb a line).

#include <QApplication>
#include <QColorDialog>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTextStream>
#include <cstdio>

static QString storePath()
{
    QString base = qEnvironmentVariable("XDG_STATE_HOME");
    if (base.isEmpty())
        base = QDir::homePath() + QStringLiteral("/.local/state");
    return base + QStringLiteral("/eidos/custom-colours");
}

static void loadCustom()
{
    QFile file(storePath());
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return;
    QTextStream in(&file);
    for (int i = 0; i < QColorDialog::customCount() && !in.atEnd(); ++i) {
        const QColor c = QColor::fromString(in.readLine().trimmed());
        if (c.isValid())
            QColorDialog::setCustomColor(i, c);
    }
}

static void saveCustom()
{
    QDir().mkpath(QFileInfo(storePath()).absolutePath());
    QSaveFile file(storePath());
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text))
        return;
    QTextStream out(&file);
    for (int i = 0; i < QColorDialog::customCount(); ++i)
        out << QColorDialog::customColor(i).name(QColor::HexArgb) << '\n';
    out.flush();
    file.commit();
}

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("eidos-colour-picker"));
    app.setDesktopFileName(QStringLiteral("org.kde.kdialog"));

    QString title = QStringLiteral("Choose a colour");
    QColor initial = Qt::white;
    const QStringList args = app.arguments();
    for (int i = 1; i + 1 < args.size(); ++i) {
        if (args[i] == QLatin1String("--title"))
            title = args[++i];
        else if (args[i] == QLatin1String("--default")) {
            const QColor c = QColor::fromString(args[++i]);
            if (c.isValid())
                initial = c;
        }
    }

    loadCustom();
    QColorDialog dialog(initial);
    dialog.setWindowTitle(title);
    const bool accepted = dialog.exec() == QDialog::Accepted;
    // Saved on Cancel too: adding custom colours and cancelling still keeps them.
    saveCustom();
    if (!accepted)
        return 1;
    std::printf("%s\n", qPrintable(dialog.selectedColor().name(QColor::HexRgb)));
    std::fflush(stdout);
    return 0;
}
