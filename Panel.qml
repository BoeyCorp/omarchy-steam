import QtQuick 6.11
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Model.js" as Model

// Steam quick-launch: a bar icon with a popup list of the locally installed
// games. The list comes from bin/steam-library, which reads the Steam
// appmanifest files directly, so it works while Steam is closed.
Panel {
  id: root
  moduleName: "boeycorp.steam"
  ipcTarget: "boeycorp.steam"
  manageIpc: false

  readonly property string pluginDir: decodeURIComponent(Qt.resolvedUrl(".").toString().replace(/^file:\/\//, ""))
  readonly property string sortBy: String(setting("sortBy", "recent"))
  readonly property bool showTools: setting("showTools", false) === true
  readonly property int maxItems: Number(setting("maxItems", 20)) || 20

  property var allApps: []
  readonly property var apps: Model.sortApps(allApps, sortBy).slice(0, maxItems)
  property bool loading: false
  property bool loaded: false
  property string lastError: ""

  property int appIndex: 0
  property bool cursorActive: false

  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color urgent: bar ? bar.urgent : Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function refresh() {
    if (scanProc.running) return
    root.loading = true
    scanProc.command = [root.pluginDir + "bin/steam-library"].concat(root.showTools ? ["--tools"] : [])
    scanProc.running = true
  }

  function launch(app) {
    if (!app) return
    Quickshell.execDetached(["steam", "steam://rungameid/" + app.appid])
    root.close()
  }

  function openLibrary() {
    Quickshell.execDetached(["steam", "steam://open/games"])
    root.close()
  }

  function moveCursor(dy) {
    if (root.apps.length === 0 || dy === 0) return
    root.appIndex = Math.max(0, Math.min(root.apps.length - 1, root.appIndex + dy))
    scrollCursorIntoView()
  }

  function setAppCursor(index) {
    root.cursorActive = true
    root.appIndex = index
  }

  function scrollCursorIntoView() {
    if (!panelFlick || root.appIndex < 0 || root.appIndex >= appColumn.children.length) return
    var item = appColumn.children[root.appIndex]
    Qt.callLater(function() {
      if (!item) return
      var margin = Style.space(6)
      var top = item.mapToItem(panelFlick.contentItem, 0, 0).y
      var bottom = top + item.height
      var maxY = Math.max(0, panelFlick.contentHeight - panelFlick.height)
      if (top < panelFlick.contentY + margin) panelFlick.contentY = Math.max(0, top - margin)
      else if (bottom > panelFlick.contentY + panelFlick.height - margin)
        panelFlick.contentY = Math.min(maxY, bottom + margin - panelFlick.height)
    })
  }

  onOpenedChanged: if (opened) {
    cursorActive = false
    appIndex = 0
    if (panelFlick) panelFlick.contentY = 0
    refresh()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }
  onShowToolsChanged: refresh()
  onAppsChanged: if (appIndex >= apps.length) appIndex = Math.max(0, apps.length - 1)
  Component.onCompleted: refresh()

  Process {
    id: scanProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var parsed = JSON.parse(String(text || "[]"))
          root.allApps = Array.isArray(parsed) ? parsed : []
          root.lastError = ""
        } catch (e) {
          root.lastError = "Could not read the Steam library"
        }
        root.loaded = true
      }
    }
    onExited: function(exitCode) {
      root.loading = false
      if (exitCode !== 0) root.lastError = "Steam library scan failed (exit " + exitCode + ")"
    }
  }

  IpcHandler {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): string { root.refresh(); return "ok" }
    function launch(appid: string): string {
      for (var i = 0; i < root.allApps.length; i++)
        if (root.allApps[i].appid === appid) { root.launch(root.allApps[i]); return "ok" }
      return "not installed"
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: ""
    tooltipText: "Steam"
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.openLibrary()
      else if (buttonCode === Qt.MiddleButton && root.apps.length > 0) root.launch(root.apps[0])
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(400))
    contentHeight: panel.fittedContentHeight(column.implicitHeight, Style.space(560))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) { root.cursorActive = true; return }
        root.moveCursor(dy)
      }
      onActivateRequested: if (root.cursorActive) root.launch(root.apps[root.appIndex])
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "r" || t === "R") root.refresh()
        else if (t === "s" || t === "S") root.openLibrary()
        else if (t >= "1" && t <= "9" && Number(t) <= root.apps.length) root.launch(root.apps[Number(t) - 1])
      }

      Flickable {
        id: panelFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: column
          width: panelFlick.width
          spacing: Style.space(12)

          PanelHero {
            id: hero
            width: parent.width
            title: "Steam"
            meta: root.loading && !root.loaded ? "Reading library…"
              : root.allApps.length === 1 ? "1 game installed"
              : root.allApps.length + " games installed"
            foreground: root.foreground
            fontFamily: root.fontFamily
            iconComponent: Component {
              Text {
                text: ""
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
              }
            }
            trailingControl: Component {
              PanelActionButton {
                iconText: "󰀻"
                tooltipText: "Open Steam library"
                foreground: hero.foreground
                fontFamily: hero.fontFamily
                onClicked: root.openLibrary()
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: root.lastError !== ""
            width: parent.width
            text: root.lastError
            color: root.urgent
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          PanelSeparator { foreground: root.foreground }

          PanelSectionHeader {
            text: root.sortBy === "name" ? "INSTALLED" : "RECENTLY PLAYED"
            foreground: root.foreground
            fontFamily: root.fontFamily
          }

          Text {
            visible: root.loaded && root.apps.length === 0
            width: parent.width
            text: "No installed games found."
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            horizontalAlignment: Text.AlignHCenter
          }

          Column {
            id: appColumn
            visible: root.apps.length > 0
            width: parent.width
            spacing: Style.space(6)

            Repeater {
              model: root.apps
              AppRow {
                required property var modelData
                required property int index
                width: appColumn.width
                app: modelData
                rowIndex: index
              }
            }
          }
        }
      }
    }
  }

  component AppRow: CursorSurface {
    id: appRow
    property var app: null
    property int rowIndex: 0

    hasCursor: root.cursorActive && root.appIndex === rowIndex
    foreground: root.foreground
    implicitHeight: Math.max(rowContent.implicitHeight, Style.space(32)) + Style.spacing.rowPaddingX

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onEntered: root.setAppCursor(appRow.rowIndex)
      onClicked: root.launch(appRow.app)
    }

    RowLayout {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Style.space(10)
      anchors.rightMargin: Style.space(10)
      spacing: Style.space(10)

      Item {
        Layout.preferredWidth: Style.space(32)
        Layout.preferredHeight: Style.space(32)
        Layout.alignment: Qt.AlignVCenter

        Image {
          id: icon
          anchors.fill: parent
          source: appRow.app && appRow.app.icon ? "file://" + appRow.app.icon : ""
          fillMode: Image.PreserveAspectFit
          smooth: true
          asynchronous: true
        }

        Text {
          anchors.centerIn: parent
          visible: icon.status !== Image.Ready
          text: ""
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.icon
        }
      }

      ColumnLayout {
        id: rowContent
        Layout.fillWidth: true
        spacing: Style.space(1)

        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          text: appRow.app ? appRow.app.name : ""
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          text: Model.appMeta(appRow.app)
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
      }

      Text {
        visible: appRow.rowIndex < 9
        text: String(appRow.rowIndex + 1)
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        Layout.alignment: Qt.AlignVCenter
      }
    }
  }
}
