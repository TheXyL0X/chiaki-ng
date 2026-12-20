pragma Singleton
import QtQuick

// Jetons de design du fork : toutes les couleurs/tailles passent par ici.
// Modifier ce fichier change l'apparence de toute l'application.
QtObject {
    // --- Surfaces ---
    readonly property color bg: "#080B10"
    readonly property color bgGlow: "#0D1520"
    readonly property color surface: "#10151C"
    readonly property color surfaceHover: "#151D27"
    readonly property color surfaceActive: "#1A2431"
    readonly property color border: "#1F2A38"
    readonly property color borderStrong: "#2C3A4D"

    // --- Accent ---
    // Contrast verified against WCAG AA: white text on accent = 5.18:1,
    // white on accentHover = 4.65:1, accent on all surfaces >= 3.0:1.
    readonly property color accent: "#2A67DA"
    readonly property color accentHover: "#2B6FE6"
    readonly property color accentPress: "#245FD1"
    readonly property color accentSoft: "#14243D"

    // --- Texte ---
    readonly property color text: "#E8EEF6"
    readonly property color textMuted: "#8B9BB0"
    // >= 4.5:1 on surfaceActive (#1A2431): 4.54:1; 5.31:1 on surface.
    readonly property color textFaint: "#788CA4"

    // --- États ---
    readonly property color success: "#3DD68C"
    readonly property color warning: "#F5A524"
    readonly property color danger: "#F05252"

    // --- Formes ---
    readonly property int radius: 16
    readonly property int radiusSmall: 10
    readonly property int spacing: 8

    // --- Typographie ---
    readonly property int h1: 26
    readonly property int h2: 18
    readonly property int body: 14
    readonly property int small: 12
    readonly property int tiny: 11
}
