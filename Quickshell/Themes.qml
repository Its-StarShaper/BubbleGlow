pragma Singleton
import QtQuick
// Welcome to the BubbleGlow themes config!
// here change whatever the hell your heart deisres.
// just keep a backup in case updates wipe it.
// we tried to make it as readable as humanly possible, 
// but just read the wiki:
// https://sites.google.com/view/bubbleglow/home
// this wiki is undone btw so heads up

QtObject {
    property QtObject magenta: QtObject { // #RRGGBB format, I don't make the rules
        property color brightAccent: "#ffadf1"
        property color lightAccent:  "#ff77e8"
        property color mainAccent:   "#ff02d4"
        property color darkAccent:   "#8c0175"
        property color dullAccent:   "#7c2f70"
    }
    
    property QtObject rose: QtObject {
        property color brightAccent: "#ffadc8"
        property color lightAccent:  "#ff77a4"
        property color mainAccent:   "#ff0256"
        property color darkAccent:   "#8c012f"
        property color dullAccent:   "#7c2f49"
    }
    
    property QtObject purple: QtObject {
        property color brightAccent: "#e3adff"
        property color lightAccent:  "#d177ff"
        property color mainAccent:   "#aa02ff"
        property color darkAccent:   "#5d018c"
        property color dullAccent:   "#632f7c"
    }
                
    property QtObject femme: QtObject {
        property color brightAccent: "#FCFCFC"
        property color lightAccent:  "#F490AC"
        property color mainAccent:   "#F25484"
        property color darkAccent:   "#49324E"
        property color dullAccent:   "#473C44"
    }
}