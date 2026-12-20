import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "LockModel.js" as LockModel

// The lock screen's look. Service.qml is Omarchy's own lock service, copied
// unchanged; it drives this view through the same properties and signals as
// the stock LockView, so authentication is exactly Omarchy's.
Item {
  id: root

  property string backgroundPath: ""
  property string videoPosterPath: ""
  property int backgroundVersion: 0
  property string backgroundVersionPrefix: "v"
  property size wallpaperDecodeSize: Qt.size(0, 0)
  property bool fingerprintConfigured: false
  property bool fingerprintUnavailable: false
  property bool authenticatingPassword: false
  property string failureMessage: ""
  property int failedAttempts: 0
  property bool inputEnabled: true
  property bool loadBackground: true
  property string passwordText: ""
  property bool syncingPasswordText: false
  property bool viewReady: false

  // Showing: locked, or the preview. Nothing here polls or runs while hidden.
  readonly property bool live: loadBackground

  readonly property string placeholderText: Commons.I18n.t("lock.enterPassword")
  readonly property int fieldHeight: Math.round(Style.font.heading * 3.4)
  readonly property int fieldWidth: Math.round(fieldHeight * 6.6)
  readonly property int fieldRadius: Style.cornerRadius > 0 ? Math.round(fieldHeight / 2) : 0
  readonly property int fieldFontSize: Math.round(Style.font.heading * 1.05)
  readonly property int dotFullSize: Math.round(Style.font.heading * 0.72)
  readonly property real dotGapRatio: 0.7
  readonly property real dotSize: LockModel.dotSize(dotModel.count, passwordInput.width - 4, dotFullSize, dotGapRatio)
  readonly property int clockSize: Math.round(Math.max(Style.font.display * 3, Math.min(height * 0.13, Style.font.display * 6.5)))
  // Space kept clear on each side of the field for the fingerprint icon, so the
  // centered dots never run under it.
  readonly property real fingerprintReserve: fingerprintConfigured ? Math.round(fingerprintIcon.implicitWidth + 12) : 0
  readonly property bool errorState: failureMessage.length > 0
  readonly property bool fieldFocused: passwordInput.activeFocus && inputEnabled
  readonly property color glowColor: errorState ? Commons.Color.lock.borderError : Commons.Color.lock.borderActive

  // A video wallpaper shows its still poster: nothing plays behind the lock.
  readonly property bool video: Util.isVideoPath(root.backgroundPath)

  // Caps Lock, for the warning under the field.
  property bool capsLock: false
  property bool keyboardRefreshPending: false

  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!(battery && battery.ready !== false && battery.isPresent && battery.isLaptopBattery)
  readonly property bool batteryCharging: hasBattery && !UPower.onBattery

  readonly property var formatLocale: Qt.locale(Commons.I18n.formatLocale)
  readonly property string timePattern: formatLocale.timeFormat(Locale.ShortFormat)
  readonly property string meridiemPattern: LockModel.meridiemPattern(timePattern)
  readonly property string meridiemText: meridiemPattern ? clock.date.toLocaleTimeString(formatLocale, meridiemPattern) : ""
  readonly property string timeText: LockModel.timeWithoutMeridiem(clock.date.toLocaleTimeString(formatLocale, timePattern), meridiemText)
  readonly property string datePattern: LockModel.dateWithoutYear(formatLocale.dateFormat(Locale.LongFormat))

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  signal submitPassword(string password)
  signal passwordTextEdited(string password)
  signal clearFailureRequested()
  signal wakeRequested()

  function forcePasswordFocus() {
    passwordInput.forceActiveFocus()
  }

  function clearPassword() {
    passwordTextEdited("")
  }

  // Waking a DPMS-blanked display can stall the compositor for seconds while
  // the monitor modesets, so the wake key's release arrives late and client-side
  // key repeat floods the field with that character. A held key has no business
  // typing a password; only holding Backspace/Delete to clear stays useful.
  function dropsAutoRepeat(key) {
    return key !== Qt.Key_Backspace && key !== Qt.Key_Delete
  }

  function syncPasswordText() {
    if (passwordInput.text === passwordText) return
    syncingPasswordText = true
    passwordInput.text = passwordText
    syncingPasswordText = false
  }

  // The field loses focus while a password is checked (it is disabled then),
  // and forcing focus onto it would not stick until the check ends.
  function restorePasswordFocus() {
    if (inputEnabled && passwordInput.enabled && !passwordInput.activeFocus) forcePasswordFocus()
  }

  // One dot per character. Adding and removing them one at a time is what lets
  // each new dot pop in and each deleted one shrink away.
  function syncDots() {
    var n = passwordInput.text.length
    while (dotModel.count < n) dotModel.append({ dot: dotModel.count })
    while (dotModel.count > n) dotModel.remove(dotModel.count - 1)
  }

  function refreshKeyboard() {
    if (!live) return
    if (keyboardQuery.running) {
      keyboardRefreshPending = true
      return
    }
    keyboardRefreshPending = false
    keyboardQuery.running = true
  }

  onPasswordTextChanged: syncPasswordText()
  onLiveChanged: if (live) refreshKeyboard()
  // Shake on a wrong password, not on initial construction or reset to 0.
  onFailedAttemptsChanged: {
    if (!viewReady) return
    if (failedAttempts > 0 && !Style.reduceMotion) {
      shakeAnimation.restart()
    } else {
      shakeAnimation.stop()
      shakeTransform.x = 0
    }
  }
  onInputEnabledChanged: {
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
  }

  // A VT switch, which the NVIDIA driver forces around every suspend, takes the
  // keyboard away and Qt drops the field's focus with it. Nothing gives it back
  // when the keyboard returns, so typing went nowhere until the field was clicked.
  Window.onActiveFocusItemChanged: Qt.callLater(restorePasswordFocus)
  Component.onCompleted: {
    viewReady = true
    syncPasswordText()
    syncDots()
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
    refreshKeyboard()
  }

  ListModel { id: dotModel }

  SystemClock {
    id: clock
    enabled: root.live
    precision: SystemClock.Minutes
  }

  Process {
    id: keyboardQuery
    command: ["hyprctl", "devices", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.capsLock = LockModel.readCapsLock(text)
      }
    }
    onExited: if (root.keyboardRefreshPending) Qt.callLater(root.refreshKeyboard)
  }

  // Caps Lock flips after its key event lands, so read the state a moment later.
  Timer {
    id: capsReadTimer
    interval: 80
    onTriggered: root.refreshKeyboard()
  }

  Rectangle {
    anchors.fill: parent
    color: Commons.Color.background

    BackgroundMedia {
      id: wallpaper
      objectName: "lockWallpaper"
      anchors.fill: parent
      path: root.loadBackground ? (root.video ? root.videoPosterPath : root.backgroundPath) : ""
      version: root.backgroundVersion
      versionPrefix: root.backgroundVersionPrefix
      // Decode only once sized, at the lock's own size, the size the lock
      // service keeps decoded ahead of the lock so the first frame has it.
      cached: true
      constrainDecode: true
      decodeSize: root.wallpaperDecodeSize.width > 0 && root.wallpaperDecodeSize.height > 0
        ? root.wallpaperDecodeSize
        : Qt.size(width, height)
    }

    // Softer than stock: the wallpaper still reads as itself, just out of focus.
    MultiEffect {
      anchors.fill: wallpaper
      source: wallpaper
      autoPaddingEnabled: false
      blurEnabled: root.loadBackground && wallpaper.ready
      blur: 0.85
      blurMax: 64
      blurMultiplier: 1.0
      brightness: -0.06
      saturation: 0.1
    }

    // A dark vignette keeps the clock and field readable on any wallpaper.
    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeWidth: -1
        strokeColor: "transparent"
        startX: 0; startY: 0
        fillGradient: RadialGradient {
          centerX: root.width / 2
          centerY: root.height / 2
          centerRadius: Math.sqrt(root.width * root.width + root.height * root.height) / 2
          focalX: centerX
          focalY: centerY
          GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.12) }
          GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.22) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.62) }
        }
        PathLine { x: root.width; y: 0 }
        PathLine { x: root.width; y: root.height }
        PathLine { x: 0; y: root.height }
        PathLine { x: 0; y: 0 }
      }
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      onClicked: { root.wakeRequested(); root.forcePasswordFocus() }
      onPositionChanged: root.wakeRequested()
    }

    // Clock and date, above the field.
    Column {
      id: clockColumn
      objectName: "lockClock"
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: inputField.top
      anchors.bottomMargin: Math.round(root.clockSize * 0.42)
      spacing: -Math.round(root.clockSize * 0.12)
      layer.enabled: true
      layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: "black"
        shadowOpacity: 0.35
        shadowBlur: 0.8
        shadowVerticalOffset: 2
      }

      Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: timeLabel.implicitWidth + (meridiemLabel.visible ? meridiemLabel.anchors.leftMargin + meridiemLabel.implicitWidth : 0)
        height: timeLabel.implicitHeight

        Text {
          id: timeLabel
          textFormat: Text.PlainText
          text: root.timeText
          color: Commons.Color.lock.text
          font.family: Style.font.family
          font.pixelSize: root.clockSize
          font.weight: Font.Light
          font.letterSpacing: -Math.round(root.clockSize * 0.03)
        }

        Text {
          id: meridiemLabel
          textFormat: Text.PlainText
          visible: root.meridiemText.length > 0
          anchors.left: timeLabel.right
          anchors.leftMargin: Math.round(root.clockSize * 0.08)
          anchors.baseline: timeLabel.baseline
          text: root.meridiemText
          color: Commons.Color.lock.text
          opacity: 0.75
          font.family: Style.font.family
          font.pixelSize: Math.round(root.clockSize * 0.26)
          font.weight: Font.Normal
        }
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: clock.date.toLocaleDateString(root.formatLocale, root.datePattern).toLocaleUpperCase(root.formatLocale.name)
        color: Commons.Color.lock.text
        opacity: 0.8
        font.family: Style.font.family
        font.pixelSize: Math.round(Style.font.heading * 1.1)
        font.letterSpacing: Math.round(Style.font.heading * 0.28)
      }
    }

    // The focus glow, under the field.
    RectangularShadow {
      anchors.fill: inputField
      radius: inputField.radius
      blur: Math.round(root.fieldHeight * 0.55)
      spread: 0
      color: root.glowColor
      opacity: root.errorState ? 0.75 : (root.fieldFocused ? 0.6 : 0)
      transform: Translate { x: shakeTransform.x }
      Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      Behavior on color { ColorAnimation { duration: Style.duration(180) } }
    }

    Rectangle {
      id: inputField
      objectName: "lockField"
      width: root.fieldWidth
      height: root.fieldHeight
      anchors.centerIn: parent
      anchors.verticalCenterOffset: Math.round(root.clockSize * 0.32)
      radius: root.fieldRadius
      clip: true
      // Frosted: a see-through tint of the theme's background over the blur.
      color: Util.alpha(Commons.Color.background, 0.42)
      border.width: 1
      border.color: root.errorState
        ? Commons.Color.lock.borderError
        : (root.fieldFocused ? Util.alpha(Commons.Color.lock.borderActive, 0.8) : Util.alpha(Commons.Color.lock.text, 0.18))
      Behavior on border.color { ColorAnimation { duration: Style.duration(180) } }

      transform: Translate {
        id: shakeTransform

        // A head shaking no: four swings that die down, 250ms in all.
        SequentialAnimation on x {
          id: shakeAnimation
          running: false
          NumberAnimation { to: -14; duration: Style.duration(45); easing.type: Easing.OutQuad }
          NumberAnimation { to: 12; duration: Style.duration(65); easing.type: Easing.InOutSine }
          NumberAnimation { to: -8; duration: Style.duration(55); easing.type: Easing.InOutSine }
          NumberAnimation { to: 4; duration: Style.duration(45); easing.type: Easing.InOutSine }
          NumberAnimation { to: 0; duration: Style.duration(40); easing.type: Easing.OutQuad }
        }
      }

      // A faint highlight along the top edge, like light on glass.
      Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, parent.radius - 1)
        gradient: Gradient {
          GradientStop { position: 0.0; color: Util.alpha(Commons.Color.lock.text, 0.07) }
          GradientStop { position: 0.5; color: "transparent" }
        }
      }

      // Takes the keys. Its own text is never drawn: the dots below show it.
      TextInput {
        id: passwordInput
        anchors.fill: parent
        anchors.leftMargin: 22 + root.fingerprintReserve
        anchors.rightMargin: 22 + root.fingerprintReserve
        verticalAlignment: TextInput.AlignVCenter
        horizontalAlignment: TextInput.AlignHCenter
        activeFocusOnPress: true
        clip: true
        enabled: root.inputEnabled && !root.authenticatingPassword
        readOnly: root.authenticatingPassword
        echoMode: TextInput.Password
        passwordCharacter: "\u25CF"
        passwordMaskDelay: 0
        color: "transparent"
        selectionColor: "transparent"
        selectedTextColor: "transparent"
        font.family: Style.font.family
        font.pixelSize: root.fieldFontSize
        cursorVisible: false
        cursorDelegate: Item { width: 0 }

        onTextChanged: {
          root.syncDots()
          if (!root.syncingPasswordText) root.passwordTextEdited(text)
          if (text.length > 0) root.wakeRequested()
          if (text.length > 0 && root.failureMessage.length > 0) root.clearFailureRequested()
        }

        onAccepted: {
          var submitted = root.passwordText
          root.passwordTextEdited("")
          if (submitted.length > 0) root.submitPassword(submitted)
        }

        Keys.onPressed: function(event) {
          root.wakeRequested()
          if (event.key === Qt.Key_CapsLock) {
            capsReadTimer.restart()
          } else {
            var caps = LockModel.capsFromKey(event.text, event.modifiers & Qt.ShiftModifier)
            if (caps !== null) root.capsLock = caps
          }
          if (event.isAutoRepeat && root.dropsAutoRepeat(event.key)) {
            event.accepted = true
            return
          }
          if (event.key === Qt.Key_Escape || (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_U)) {
            root.passwordTextEdited("")
            event.accepted = true
          }
        }
        Keys.onReleased: function(event) {
          if (event.key === Qt.Key_CapsLock) capsReadTimer.restart()
        }
      }

      ListView {
        id: dots
        objectName: "lockDots"
        anchors.centerIn: passwordInput
        height: Math.ceil(root.dotFullSize * 1.2)
        width: Math.min(passwordInput.width, Math.ceil(dotModel.count * root.dotSize + Math.max(0, dotModel.count - 1) * spacing))
        orientation: ListView.Horizontal
        interactive: false
        spacing: root.dotSize * root.dotGapRatio
        model: dotModel
        Behavior on width { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

        delegate: Rectangle {
          y: (dots.height - height) / 2
          width: root.dotSize
          height: root.dotSize
          radius: root.dotSize / 2
          color: Commons.Color.lock.text
        }

        add: Transition {
          ParallelAnimation {
            NumberAnimation { property: "scale"; from: 0.4; to: 1; duration: Style.duration(160); easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(120); easing.type: Easing.OutCubic }
          }
        }
        remove: Transition {
          ParallelAnimation {
            NumberAnimation { property: "scale"; to: 0.4; duration: Style.duration(110); easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; to: 0; duration: Style.duration(110); easing.type: Easing.OutCubic }
          }
        }
        displaced: Transition {
          NumberAnimation { property: "x"; duration: Style.duration(140); easing.type: Easing.OutCubic }
        }
      }

      Text {
        textFormat: Text.PlainText
        anchors.fill: passwordInput
        text: root.authenticatingPassword ? Commons.I18n.t("lock.checking") : (root.failureMessage.length > 0 ? root.failureMessage : root.placeholderText)
        visible: passwordInput.text.length === 0
        color: root.authenticatingPassword ? Commons.Color.lock.text : (root.failureMessage.length > 0 ? Commons.Color.lock.textError : Commons.Color.lock.placeholder)
        font.family: Style.font.family
        font.pixelSize: root.fieldFontSize
        font.italic: !root.authenticatingPassword && root.failureMessage.length > 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
      }

      // Fingerprint hint inside the field's right edge when a sensor is
      // enrolled. A reader the shell cannot reach crosses out rather than
      // disappears, so it stops inviting touches that can never unlock.
      Text {
        id: fingerprintIcon
        objectName: "fingerprintIndicator"
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: 22
        anchors.verticalCenter: parent.verticalCenter
        visible: root.fingerprintConfigured
        text: root.fingerprintUnavailable ? "\u{F0EB1}" : "\u{F0237}"
        color: root.fingerprintUnavailable ? Commons.Color.lock.textError : Commons.Color.lock.placeholder
        font.family: Style.font.family
        font.pixelSize: Math.round(root.fieldFontSize * 1.1)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
      }
    }

    // Warnings under the field.
    Column {
      anchors.top: inputField.bottom
      anchors.topMargin: 18
      anchors.horizontalCenter: inputField.horizontalCenter
      spacing: 10

      Rectangle {
        id: capsBadge
        objectName: "capsLockWarning"
        readonly property bool shown: root.capsLock && root.live
        anchors.horizontalCenter: parent.horizontalCenter
        width: capsRow.implicitWidth + 24
        height: capsRow.implicitHeight + 10
        radius: Style.cornerRadius > 0 ? height / 2 : 0
        color: Util.alpha(Commons.Color.warning, 0.16)
        border.width: 1
        border.color: Util.alpha(Commons.Color.warning, 0.45)
        opacity: shown ? 1 : 0
        scale: shown ? 1 : 0.96
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(capsBadge.shown ? 180 : 120); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

        Row {
          id: capsRow
          anchors.centerIn: parent
          spacing: 8
          Text {
            textFormat: Text.PlainText
            text: "\u{F0632}"
            color: Commons.Color.warning
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
            anchors.verticalCenter: parent.verticalCenter
          }
          Text {
            textFormat: Text.PlainText
            text: strings.t("capsLock")
            color: Commons.Color.warning
            font.family: Style.font.family
            font.pixelSize: Style.font.title
            anchors.verticalCenter: parent.verticalCenter
          }
        }
      }

      // The crossed-out icon alone does not say the reader is broken, so the
      // words carry the explanation.
      Text {
        objectName: "fingerprintUnavailableNotice"
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.fingerprintConfigured && root.fingerprintUnavailable
        text: Commons.I18n.t("lock.fingerprintUnavailable")
        color: Commons.Color.lock.textError
        font.family: Style.font.family
        font.pixelSize: Style.font.heading
        font.italic: true
        horizontalAlignment: Text.AlignHCenter
      }
    }

    // The battery along the bottom, on a laptop.
    Row {
      objectName: "lockStatus"
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Math.round(Style.font.heading * 2.4)
      spacing: Math.round(Style.font.heading * 1.6)
      opacity: 0.72
      layer.enabled: true
      layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: "black"
        shadowOpacity: 0.35
        shadowBlur: 0.6
      }

      Row {
        objectName: "lockBattery"
        visible: root.hasBattery
        spacing: 6
        Text {
          textFormat: Text.PlainText
          text: root.hasBattery ? LockModel.batteryIcon(root.battery.percentage, root.batteryCharging) : ""
          color: Commons.Color.lock.text
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
          anchors.verticalCenter: parent.verticalCenter
        }
        Text {
          textFormat: Text.PlainText
          text: root.hasBattery ? strings.t("batteryPercent").arg(Commons.I18n.formatNumber(Math.round(root.battery.percentage * 100))) : ""
          color: Commons.Color.lock.text
          font.family: Style.font.family
          font.pixelSize: Style.font.title
          anchors.verticalCenter: parent.verticalCenter
        }
      }
    }
  }
}
