import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model
import "components"

Panel {
  id: root
  moduleName: "mihoro.omarchy"
  ipcTarget: "mihoro.omarchy"
  manageIpc: false

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent

  SystemTheme {
    id: systemTheme
  }
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  property bool cursorActive: false
  property int cursorIndex: 0
  property int modeCursor: 0
  property int panelPage: 1

  // Whether the nodes section is open. It lives here, not in the section: the
  // cursor target list is built before that object exists, and it is what
  // decides whether the groups are in it. Closed on every panel open — the
  // section is a detour, not the panel's subject.
  property bool nodesExpanded: false

  // One flat list of what the keyboard can reach, rebuilt from the service
  // state. A panel this shallow does not need per-section cursors: the order
  // here is the order on screen.
  readonly property var targets: {
    if (root.panelPage === 2) {
      // The rows come first and in list order, so a row's index in the
      // subscription list is its index here.
      var subs = []
      var items = mihoro.subscriptionList
      for (var i = 0; i < items.length; i++) subs.push("sub:" + items[i].id)
      subs.push("update")
      subs.push("add")
      return subs
    }
    if (root.panelPage === 3) return ["install"]
    if (root.panelPage === 4) return ["route-test"]
    if (root.panelPage === 5) return []
    if (!mihoro.probe.mihoroInstalled) return ["setup"]
    if (!mihoro.initialized) return ["setup"]
    var list = ["power"]
    if (mihoro.canSwitchMode) list.push("mode")
    // Only the groups on screen: the section is opened from the mode row's
    // icon, and keeping targets for hidden rows would walk the cursor through
    // rows nobody can see.
    if (nodesExpanded)
      for (var i = 0; i < mihoro.proxyGroups.length; i++) list.push("node:" + mihoro.proxyGroups[i].name)
    list.push("subscription")
    return list
  }

  // Which group's picker the cursor is on, or -1. Group targets are named
  // "node:<group>" so one flat list keeps power, modes, nodes, and the
  // subscription in screen order.
  readonly property int nodeCursorIndex: {
    var target = cursorTarget
    if (target.indexOf("node:") !== 0) return -1
    var name = target.substring(5)
    for (var i = 0; i < mihoro.proxyGroups.length; i++)
      if (mihoro.proxyGroups[i].name === name) return i
    return -1
  }

  readonly property string cursorTarget: {
    if (!cursorActive) return ""
    if (cursorIndex < 0 || cursorIndex >= targets.length) return ""
    return targets[cursorIndex]
  }

  readonly property string dashboardUrl: mihoro.apiBase !== "" && mihoro.config.externalUi !== ""
    ? mihoro.apiBase + "/ui"
    : ""

  readonly property string barTooltip: mihoro.active
    ? "Mihoro · " + Model.modeLabel(mihoro.mode)
    : "Mihoro · " + mihoro.connection.label

  function clampCursor() {
    if (targets.length === 0) { cursorIndex = 0; return }
    if (cursorIndex < 0) cursorIndex = 0
    if (cursorIndex > targets.length - 1) cursorIndex = targets.length - 1
  }

  function moveCursor(dx, dy) {
    cursorActive = true
    clampCursor()
    if (dx !== 0 && cursorTarget === "mode") {
      modeCursor = Math.max(0, Math.min(Model.MODES.length - 1, modeCursor + dx))
      return
    }
    if (dy !== 0) {
      cursorIndex = Math.max(0, Math.min(targets.length - 1, cursorIndex + dy))
      if (cursorTarget === "mode") modeCursor = Model.modeIndex(mihoro.mode)
    }
  }

  function activateCursor() {
    clampCursor()
    var target = cursorTarget
    if (target === "power") mihoro.toggleService()
    else if (target === "mode") root.requestMode(Model.MODES[modeCursor].value)
    else if (target.indexOf("node:") === 0) nodesSection.activateGroup(target.substring(5))
    else if (target === "subscription") root.openSubscriptionPage()
    else if (target.indexOf("sub:") === 0) mihoro.selectSubscription(target.substring(4))
    else if (target === "add") subscription.beginAdd()
    else if (target === "update") mihoro.updateSubscription()
    else if (target === "install") mihoro.openInstallationGuide()
    else if (target === "route-test") mihoro.testRoutes()
    else if (target === "setup") {
      if (!mihoro.probe.mihoroInstalled) root.openInstallPage()
      else {
        root.openSubscriptionPage()
        subscription.beginAdd()
      }
    }
  }

  function requestMode(value) {
    var action = Model.modeSelectionAction(value, mihoro.mode)
    if (action === "choose_proxy") {
      modeSection.selectingGlobal = true
      mihoro.refreshProxies()
    } else {
      modeSection.selectingGlobal = false
      mihoro.cancelGlobalSelection()
      if (action === "switch") mihoro.setMode(value)
    }
  }

  function selectSubscriptionAt(index) {
    var items = mihoro.subscriptionList
    if (index < 0 || index >= items.length) return
    mihoro.selectSubscription(items[index].id)
  }

  function openSubscriptionPage() {
    panelPage = 2
    cursorActive = false
    cursorIndex = 0
    if (panelFlick) panelFlick.contentY = 0
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function leaveSubscriptionPage() {
    subscription.cancelEdit()
    panelPage = 1
    cursorActive = false
    cursorIndex = 0
    if (panelFlick) panelFlick.contentY = 0
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function openInstallPage() {
    panelPage = 3
    cursorActive = false
    cursorIndex = 0
    if (panelFlick) panelFlick.contentY = 0
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function leaveInstallPage() {
    panelPage = 1
    cursorActive = false
    cursorIndex = 0
    if (panelFlick) panelFlick.contentY = 0
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function openRouteTestPage() {
    panelPage = 4
    cursorActive = false
    cursorIndex = 0
    if (panelFlick) panelFlick.contentY = 0
    mihoro.testRoutes()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function leaveRouteTestPage() {
    panelPage = 1
    cursorActive = false
    cursorIndex = 0
    if (panelFlick) panelFlick.contentY = 0
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function openRulesPage() {
    rulesSection.begin(mihoro.activeSubscriptionId)
    panelPage = 5
    cursorActive = false
    cursorIndex = 0
    if (panelFlick) panelFlick.contentY = 0
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function leaveRulesPage() {
    panelPage = 1
    cursorActive = false
    cursorIndex = 0
    if (panelFlick) panelFlick.contentY = 0
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function cycleMode(delta) {
    if (!mihoro.canSwitchMode) return
    var current = modeSection.selectingGlobal ? Model.modeIndex("global") : Model.modeIndex(mihoro.mode)
    var next = (current + delta + Model.MODES.length) % Model.MODES.length
    root.requestMode(Model.MODES[next].value)
  }

  // `n` opens the section as well as aiming at it: with it shut there is
  // nothing to put the cursor on but the header the key just acted on.
  function focusNodes() {
    if (mihoro.proxyGroups.length === 0) return
    nodesExpanded = true
    for (var i = 0; i < targets.length; i++) {
      if (String(targets[i]).indexOf("node:") === 0) {
        cursorActive = true
        cursorIndex = i
        return
      }
    }
  }

  Service {
    id: mihoro
    settings: root.settings
    panelOpen: root.opened
  }

  onOpenedChanged: if (opened) {
    subscription.cancelEdit()
    panelPage = 1
    nodesExpanded = false
    cursorActive = false
    cursorIndex = 0
    modeCursor = Model.modeIndex(mihoro.mode)
    if (panelFlick) panelFlick.contentY = 0
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  onTargetsChanged: clampCursor()

  IpcHandler {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): string { mihoro.refresh(); return "ok" }
    function start(): string { mihoro.startService(); return "ok" }
    function stop(): string { mihoro.stopService(); return "ok" }
    function restart(): string { mihoro.restartService(); return "ok" }
    function update(): string { mihoro.updateSubscription(); return "ok" }
    function mode(value: string): string {
      if (!Model.MODES.some(function(entry) { return entry.value === String(value).toLowerCase() }))
        return "expected one of rule, global, direct"
      mihoro.setMode(String(value).toLowerCase())
      return "ok"
    }
    function node(group: string, name: string): string {
      if (String(group) === "" || String(name) === "") return "expected a group and a node name"
      mihoro.selectNode(String(group), String(name))
      return "ok"
    }
    function status(): string {
      return JSON.stringify({
        state: mihoro.connection.key,
        mode: mihoro.mode,
        service: mihoro.probe.activeState,
        api: mihoro.apiState,
        core: mihoro.mihomoVersion,
        connections: mihoro.connectionCount,
        subscription: mihoro.config.remoteConfigUrl !== "",
        subscriptions: mihoro.subscriptionList.length,
        updatedAt: mihoro.probe.configMtime
      })
    }
    // Names and ids only. The URLs are bearer credentials and no caller needs
    // them to pick one.
    function subscriptions(): string {
      return JSON.stringify(mihoro.subscriptionList.map(function(entry) {
        return { id: entry.id, name: entry.name, active: entry.id === mihoro.activeSubscriptionId }
      }))
    }
    function select(value: string): string {
      var wanted = String(value || "").trim()
      if (wanted === "") return "expected a subscription id or name"
      var items = mihoro.subscriptionList
      for (var i = 0; i < items.length; i++) {
        if (items[i].id !== wanted && items[i].name.toLowerCase() !== wanted.toLowerCase()) continue
        return mihoro.selectSubscription(items[i].id) ? "ok" : "already selected"
      }
      return "no subscription named " + wanted
    }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    tooltipText: root.barTooltip

    // Read from inside `iconComponent`. Both BarIconButton and PanelHero name
    // their own root object `root`, so nothing inside a Component declared here
    // refers to `root` — it would be ambiguous about which one it meant.
    readonly property color glyphColor: mihoro.active
      ? root.barForeground
      : Qt.darker(root.barForeground, 1.55)

    iconComponent: Component {
      Item {
        MihoroIcon {
          anchors.centerIn: parent
          iconSize: Style.space(12)
          color: button.glyphColor
          badgeColor: Commons.Color.urgent
          crossed: !mihoro.active
          warning: mihoro.connection.tone === "urgent"
          ringed: mihoro.active && mihoro.mode === "global"
        }
      }
    }
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.LeftButton) root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(column.implicitHeight, Style.space(600))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      // While the URL editor or a node picker is open every key belongs to
      // it, including the panel's single-letter shortcuts — a URL contains
      // `r` and `u`, and a node filter can contain any of them.
      blocked: subscription.editing || nodesSection.searchOpen

      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) { root.cursorActive = true; return }
        root.moveCursor(dx, dy)
      }
      onActivateRequested: if (root.cursorActive) root.activateCursor()
      onCloseRequested: {
        if (root.panelPage === 2) root.leaveSubscriptionPage()
        else if (root.panelPage === 3) root.leaveInstallPage()
        else if (root.panelPage === 4) root.leaveRouteTestPage()
        else if (root.panelPage === 5) root.leaveRulesPage()
        else root.close()
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(text) {
        var key = String(text || "").toLowerCase()
        if (root.panelPage === 2 && key === "u") mihoro.updateSubscription()
        else if (root.panelPage === 2 && key === "e") subscription.beginEditActive()
        else if (root.panelPage === 2 && key === "a") subscription.beginAdd()
        else if (root.panelPage === 2 && key >= "1" && key <= "9") root.selectSubscriptionAt(Number(key) - 1)
        else if (root.panelPage === 1 && key === "t") mihoro.toggleService()
        else if (root.panelPage === 1 && key === "r") mihoro.refresh()
        else if (root.panelPage === 1 && key === "s") root.openSubscriptionPage()
        else if (root.panelPage === 1 && key === "n") root.focusNodes()
        else if (root.panelPage === 1 && key === "u") mihoro.toggleTun()
        else if (root.panelPage === 1 && key === "d") {
          // Tests the group under the cursor; with the cursor elsewhere there
          // is nothing to aim the test at.
          if (root.cursorTarget.indexOf("node:") === 0) mihoro.testGroupDelay(root.cursorTarget.substring(5))
        }
        else if ((root.panelPage === 1 || root.panelPage === 4) && key === "f") mihoro.repairTunDns()
        else if (root.panelPage === 1 && key === "i") root.openInstallPage()
        else if (root.panelPage === 1 && key === "m") root.cycleMode(1)
        else if (root.panelPage === 1 && key === "1") root.requestMode("rule")
        else if (root.panelPage === 1 && key === "2") root.requestMode("global")
        else if (root.panelPage === 1 && key === "3") root.requestMode("direct")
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

          Item {
            id: header
            visible: root.panelPage === 1
            width: parent.width
            implicitHeight: Math.max(hero.implicitHeight, headerControls.implicitHeight)

            PanelHero {
              id: hero
              anchors.left: parent.left
              anchors.right: headerControls.left
              anchors.rightMargin: Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              title: "Mihoro"
              meta: mihoro.connection.key === "running"
                ? Model.modeLabel(mihoro.mode) + " mode"
                : mihoro.connection.label
              foreground: root.foreground
              fontFamily: root.fontFamily
              iconOpacity: mihoro.active ? 1.0 : 0.5
              iconComponent: Component {
                MihoroIcon {
                  iconSize: Style.font.display
                  color: hero.foreground
                  badgeColor: Commons.Color.urgent
                  crossed: !mihoro.active
                  warning: mihoro.connection.tone === "urgent"
                  ringed: mihoro.active && mihoro.mode === "global"
                }
              }
            }

            Row {
              id: headerControls
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(6)

              ToggleSwitch {
                id: powerSwitch
                anchors.verticalCenter: parent.verticalCenter
                visible: mihoro.initialized
                checked: mihoro.active
                busy: mihoro.actionRunning
                cursorRing: false
                foreground: root.foreground
                onHovered: function(on) {
                  if (!on) return
                  root.cursorActive = true
                  root.cursorIndex = root.targets.indexOf("power")
                }
                onToggled: mihoro.toggleService()

                PanelToolTip {
                  visible: powerSwitch.containsMouse
                  text: "Current status: " + mihoro.connection.label
                  fontFamily: root.fontFamily
                }
              }

              PanelMenu {
                anchors.verticalCenter: parent.verticalCenter
                textColor: root.foreground
                panelFontFamily: root.fontFamily
                dashboardUrl: root.dashboardUrl
                canOpenSubscription: mihoro.probe.mihoroInstalled
                canRestart: mihoro.initialized && mihoro.probe.unitLoaded
                canCopyProxy: mihoro.probe.mihoroInstalled && !mihoro.copyingProxyExport
                canOpenRules: mihoro.activeSubscriptionId !== "" && mihoro.rulesLoaded
                  && !mihoro.applying
                canTestRoutes: mihoro.initialized && mihoro.serviceActive && mihoro.apiState === "ok"
                canToggleTun: mihoro.canToggleTun
                tunEnabled: mihoro.tunState === true
                onTunRequested: mihoro.toggleTun()
                onRestartRequested: mihoro.restartService()
                onCopyProxyRequested: mihoro.copyProxyExport()
                onInstallRequested: root.openInstallPage()
                onSubscriptionRequested: root.openSubscriptionPage()
                onRulesRequested: root.openRulesPage()
                onRouteTestRequested: root.openRouteTestPage()
              }
            }
          }

          // One line for whatever the panel most needs to say: what it is
          // doing, what went wrong, or why the proxy is not connected. Page two
          // shows it too: a subscription that could not be switched or saved
          // reports here, and a silent no-op reads as the panel ignoring the
          // click.
          Item {
            id: noticeBlock
            visible: (root.panelPage === 1 || root.panelPage === 2 || root.panelPage === 5) && text !== ""
            width: parent.width
            implicitHeight: Math.max(noticeText.implicitHeight,
                noticeClose.visible ? noticeClose.implicitHeight : 0)
              + (offersDiagnosis ? noticeDiagnose.implicitHeight + Style.space(4) : 0)
              + (offersDnsFix ? noticeFixDns.implicitHeight + Style.space(4) : 0)
            property alias text: noticeText.text

            // One condition, read by both the button and this block's height.
            // Reading the button's own `visible` here instead would tie the
            // block to a value QQuickItem propagates downward from it: the
            // first time the button hid, the block would hide with it, and the
            // child would then read false for good. That latch is why the
            // button never appeared at all.
            readonly property bool offersDiagnosis: mihoro.actionStatus === ""
              && Model.canDiagnose(mihoro.lastErrorKind, mihoro.defaultAgent)

            // A TUN whose DNS still goes to the physical link is a fault the
            // user can only see as wrong routes, so page one names it while
            // nothing more pressing is on the line.
            readonly property bool showsDnsBypass: root.panelPage === 1
              && mihoro.actionStatus === "" && mihoro.lastError === "" && mihoro.dnsBypassed
            readonly property bool offersDnsFix: showsDnsBypass && !mihoro.repairingDns

            Text {
              id: noticeText
              anchors.left: parent.left
              anchors.top: parent.top
              anchors.right: noticeClose.visible ? noticeClose.left : parent.right
              anchors.rightMargin: noticeClose.visible ? Style.space(6) : 0
              text: mihoro.actionStatus !== "" ? mihoro.actionStatus
                : (mihoro.lastError !== "" ? mihoro.lastError
                  : (noticeBlock.showsDnsBypass ? Model.DNS_BYPASSED_NOTICE
                    : (root.panelPage === 1 ? mihoro.connection.detail : "")))
              color: (mihoro.lastError !== "" && mihoro.actionStatus === "") || noticeBlock.showsDnsBypass
                ? root.urgent : root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
              // Three lines is what a failure gets before the panel is more
              // error than panel. Qt clamps against the real width and the
              // reader's own font size; counting characters here would be wrong
              // the moment either changed. The message is already shortened and
              // redacted upstream, so a clamp can only ever drop wording.
              maximumLineCount: 3
              elide: Text.ElideRight
            }

            Button {
              id: noticeClose
              visible: mihoro.lastError !== "" && mihoro.actionStatus === ""
              anchors.right: parent.right
              anchors.top: parent.top
              text: "×"
              foreground: root.urgent
              bordered: false
              fontSize: Style.font.bodySmall
              onClicked: mihoro.clearNotice()
            }

            // Three lines cannot hold why a mihoro command failed, and the
            // panel can neither read a journal nor fetch a URL to find out.
            // Handing the whole output to the user's own agent is the honest
            // way to say more — offered as a button, never opened on its own: a
            // failed update must not spawn a terminal nobody asked for.
            Button {
              id: noticeDiagnose
              visible: noticeBlock.offersDiagnosis
              anchors.left: parent.left
              anchors.top: noticeText.bottom
              anchors.topMargin: Style.space(4)
              // `...` because it opens a terminal workflow rather than
              // finishing the job here.
              text: "Diagnose..."
              // Not urgent: urgent is failure and destruction, and the failure
              // is the line above. Not accent either, which means connected or
              // selected. An offer reads as a plain action.
              foreground: root.foreground
              bordered: true
              fontSize: Style.font.bodySmall
              onClicked: mihoro.diagnose()
            }

            Button {
              id: noticeFixDns
              visible: noticeBlock.offersDnsFix
              anchors.left: parent.left
              anchors.top: noticeText.bottom
              anchors.topMargin: Style.space(4)
              // `...` because it opens the system's password dialog.
              text: "Fix DNS..."
              foreground: root.foreground
              bordered: true
              fontSize: Style.font.bodySmall
              onClicked: mihoro.repairTunDns()
            }
          }

          SetupCard {
            visible: root.panelPage === 1 && (!mihoro.probe.mihoroInstalled || !mihoro.initialized)
            width: parent.width
            textColor: root.foreground
            panelFontFamily: root.fontFamily
            stateKey: mihoro.probe.mihoroInstalled ? "not_initialized" : "cli_missing"
            busy: mihoro.busy
            hasCursor: root.cursorTarget === "setup"
            onInstallRequested: root.openInstallPage()
            onAddUrlRequested: {
              root.openSubscriptionPage()
              subscription.beginAdd()
            }
          }

          PanelSeparator {
            visible: root.panelPage === 1 && mihoro.initialized
            foreground: root.foreground
          }

          ModeSection {
            id: modeSection
            visible: root.panelPage === 1 && mihoro.initialized
            width: parent.width
            textColor: root.foreground
            panelFontFamily: root.fontFamily
            mode: mihoro.mode
            switchable: mihoro.canSwitchMode
            pending: mihoro.pendingMode !== ""
            hint: mihoro.modeHint
            cursorIndex: root.cursorTarget === "mode" ? root.modeCursor : -1
            proxyOptions: mihoro.globalProxyOptions
            currentProxy: mihoro.pendingGlobalProxy !== "" ? mihoro.pendingGlobalProxy : mihoro.currentGlobalProxy
            onModeRequested: function(value) { root.requestMode(value) }
            onGlobalRequested: mihoro.refreshProxies()
            onProxyRequested: function(value) { mihoro.selectGlobalProxy(value) }
            onSubscriptionRequested: root.openSubscriptionPage()
            nodesAvailable: mihoro.proxyGroups.length > 0
            nodesExpanded: root.nodesExpanded
            onNodesToggleRequested: root.nodesExpanded = !root.nodesExpanded
            onChipHovered: function(index, isHovered) {
              if (!isHovered) {
                if (root.cursorTarget === "mode") root.cursorActive = false
                return
              }
              if (!mihoro.canSwitchMode) return
              root.cursorActive = true
              root.cursorIndex = root.targets.indexOf("mode")
              root.modeCursor = index
            }
          }

          PanelSeparator {
            visible: nodesSection.visible
            foreground: root.foreground
          }

          NodesSection {
            id: nodesSection
            visible: root.panelPage === 1 && mihoro.initialized
              && mihoro.proxyGroups.length > 0 && root.nodesExpanded
            width: parent.width
            textColor: root.foreground
            panelFontFamily: root.fontFamily
            fastColor: systemTheme.green
            slowColor: systemTheme.yellow
            groups: mihoro.proxyGroups
            pendingNode: mihoro.pendingNode
            testingGroup: mihoro.testingDelayGroup
            switchable: mihoro.connection.key === "running"
            cursorIndex: root.nodeCursorIndex
            expanded: root.nodesExpanded
            onNodeRequested: function(group, name) { mihoro.selectNode(group, name) }
            onTestRequested: function(group) { mihoro.testGroupDelay(group) }
            onDropdownHovered: function(index, isHovered) {
              if (!isHovered) return
              if (mihoro.proxyGroups.length === 0) return
              root.cursorActive = true
              root.cursorIndex = root.targets.indexOf("node:" + mihoro.proxyGroups[index].name)
            }
          }

          PanelSeparator {
            visible: root.panelPage === 1 && mihoro.initialized
            foreground: root.foreground
          }

          ConnectionSection {
            visible: root.panelPage === 1 && mihoro.initialized
            width: parent.width
            service: mihoro
            textColor: root.foreground
            panelFontFamily: root.fontFamily
          }

          SubscriptionSection {
            id: subscription
            visible: root.panelPage === 2 && mihoro.probe.mihoroInstalled
            width: parent.width
            service: mihoro
            textColor: root.foreground
            panelFontFamily: root.fontFamily
            cursorTarget: root.cursorTarget
            onBackRequested: root.leaveSubscriptionPage()
            onSelectRequested: function(id) { mihoro.selectSubscription(id) }
            onCommitRequested: function(id, name, url) {
              if (id === "") mihoro.addSubscription(name, url)
              else mihoro.saveSubscription(id, name, url)
            }
            onRemoveRequested: function(id) { mihoro.removeSubscription(id) }
            onUpdateRequested: mihoro.updateSubscription()
            onRowHovered: function(index, isHovered) {
              if (!isHovered) {
                root.cursorActive = false
                return
              }
              root.cursorActive = true
              root.cursorIndex = index
            }
            onEditingChanged: if (!editing) Qt.callLater(function() { keyCatcher.forceActiveFocus() })
          }

          InstallSection {
            visible: root.panelPage === 3
            width: parent.width
            service: mihoro
            textColor: root.foreground
            successColor: systemTheme.green
            panelFontFamily: root.fontFamily
            hasCursor: root.cursorTarget === "install"
            onBackRequested: root.leaveInstallPage()
            onGuideRequested: mihoro.openInstallationGuide()
          }

          RulesSection {
            id: rulesSection
            visible: root.panelPage === 5
            width: parent.width
            service: mihoro
            textColor: root.foreground
            panelFontFamily: root.fontFamily
            onBackRequested: root.leaveRulesPage()
            onApplyRequested: function(subscriptionId, rules) { mihoro.applyRules(subscriptionId, rules) }
          }

          RouteTestSection {
            visible: root.panelPage === 4
            width: parent.width
            service: mihoro
            textColor: root.foreground
            panelFontFamily: root.fontFamily
            hasCursor: root.cursorTarget === "route-test"
            onBackRequested: root.leaveRouteTestPage()
            onTestRequested: mihoro.testRoutes()
          }
        }
      }
    }
  }
}
