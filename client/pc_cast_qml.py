#!/usr/bin/env python3
"""QML frontend for the verified HyperConnect 妙享桌面 client."""
from __future__ import annotations

import json
import os
import sys
import threading
import time

os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
BASE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, BASE)

import PySide6
_QML_PYSIDE = os.path.join(BASE, "pyside_qml", "PySide6")
if os.path.isdir(_QML_PYSIDE):
    PySide6.__path__.append(_QML_PYSIDE)

from PySide6.QtCore import QObject, Property, QTimer, Qt, QUrl, Signal, Slot
from PySide6.QtGui import QColor, QGuiApplication, QIcon, QImage
from PySide6.QtQuick import QQuickImageProvider, QQuickView
from PySide6.QtQml import QQmlEngine

import cast_backend as b


class PhoneImageProvider(QQuickImageProvider):
    def __init__(self, controller: "Controller"):
        super().__init__(QQuickImageProvider.ImageType.Image)
        self.controller = controller
        self._cache = {}
        self._lock = threading.Lock()

    def requestImage(self, image_id, size, requested_size):
        store = self.controller.store
        seq, data, w, h = store.get()
        if not data or not w or not h:
            return QImage()
        # Include the store identity so a reconnect (seq resets to 1) cannot
        # serve a stale frame from the previous session.
        key = (id(store), seq)
        with self._lock:
            hit = self._cache.get(key)
            if hit is not None:
                img = hit[1]
            else:
                # Let QImage own a private copy.  Returning a QImage that
                # references a Python bytearray is unsafe: the scene graph
                # may still upload it when the decoder/provider releases the
                # buffer, which showed up as a persistent "画屏" after screen
                # transitions.  The copy is once per decoded frame (cached
                # for repeated QML requests).
                img = QImage(data, w, h, 3 * w,
                             QImage.Format.Format_RGB888).copy()
                self._cache[key] = (None, img)
                # 16 native frames is ~150 MiB and covers QML's async
                # texture upload queue.
                if len(self._cache) > 16:
                    for old in list(self._cache)[:-8]:
                        self._cache.pop(old, None)
        if size is not None:
            size.setWidth(w)
            size.setHeight(h)
        return img


class Controller(QObject):
    statusChanged = Signal()
    connectedChanged = Signal()
    hasVideoChanged = Signal()
    frameSeqChanged = Signal()
    phoneChanged = Signal()
    portChanged = Signal()
    reuseKeyChanged = Signal()
    phoneSizeChanged = Signal()
    busyChanged = Signal()
    errorOccurred = Signal(str)
    loggedInChanged = Signal()
    loginQrChanged = Signal()
    loginBusyChanged = Signal()
    cloudTextChanged = Signal()
    transferTextChanged = Signal()

    KEYMAP = {
        int(Qt.Key.Key_Escape.value): 4,
        int(Qt.Key.Key_Backspace.value): 67,
        int(Qt.Key.Key_Return.value): 66,
        int(Qt.Key.Key_Enter.value): 66,
        int(Qt.Key.Key_Tab.value): 61,
        int(Qt.Key.Key_Delete.value): 112,
        int(Qt.Key.Key_Up.value): 19,
        int(Qt.Key.Key_Down.value): 20,
        int(Qt.Key.Key_Left.value): 21,
        int(Qt.Key.Key_Right.value): 22,
        int(Qt.Key.Key_Home.value): 3,
        int(Qt.Key.Key_Menu.value): 82,
    }

    def __init__(self, parent=None):
        super().__init__(parent)
        self._phone = os.environ.get("PHONE_IP", "")
        self._port = os.environ.get("PHONE_PORT", "")
        self._reuse = True
        self._status = "就绪"
        self._connected = False
        self._busy = False
        self._has_video = False
        self._frame_seq = 0
        self._phone_w = 1200
        self._phone_h = 2608
        self._last_seq = -1
        self.store = b.FrameStore()
        self._bridge = b.Bridge()
        self._bridge.status.connect(self._on_status)
        self._bridge.error.connect(self._on_error)
        self._bridge.connected.connect(self._on_connected)
        self._bridge.disconnected.connect(self._on_disconnected)
        self._bridge.port_found.connect(self._on_port)
        self._bridge.device_found.connect(self._on_device_found)
        self._bridge.screen_reconfig.connect(self._on_screen_reconfig)
        self._bridge.video_reset.connect(self._on_video_reset)
        self._bridge.login_qr.connect(self._on_login_qr)
        self._bridge.login_done.connect(self._on_login_done)
        self._bridge.cloud_info.connect(self._on_cloud_info)
        self._bridge.transfer_progress.connect(self._on_transfer_progress)
        self._worker = None
        self._detect = None
        self._repair = None
        self._connect_when_port = False
        self._repair_attempted = False
        self._logged_in = (os.path.exists(b.LOGIN_SESSION) and
                            os.path.exists(b.LOGIN_MARKER))
        self._login_qr_path = ""
        self._login_qr_seq = 0
        self._login_busy = False
        self._cloud_text = "点击查看云空间"
        self._cloud_detail = ""
        self._transfer_text = "发送文件到手机"
        self._pressed = set()
        self._auto_reconnects = 0
        self._last_auto_reconnect = 0.0
        try:
            with open(os.path.join(b.ROOT, "runtime", "ui_state.json"),
                      encoding="utf-8") as fh:
                saved = json.load(fh)
            if saved.get("phone") and not os.environ.get("PHONE_IP_LOCK"):
                self._phone = str(saved["phone"])
                try:
                    b.PHONE = self._phone
                except Exception:
                    pass
            if not self._port and saved.get("port"):
                self._port = str(saved["port"])
        except Exception:
            pass
        self._timer = QTimer(self)
        self._timer.setInterval(16)
        self._timer.timeout.connect(self._poll_frame)
        self._timer.start()

    # ---- properties ----
    def _get_phone(self):
        return self._phone

    def _set_phone(self, v):
        v = str(v).strip()
        if v != self._phone:
            self._phone = v
            try:
                b.PHONE = v
            except Exception:
                pass
            self.phoneChanged.emit()

    phone = Property(str, _get_phone, _set_phone, notify=phoneChanged)

    def _get_port(self):
        return self._port

    def _set_port(self, v):
        v = str(v).strip()
        if v != self._port:
            self._port = v
            self.portChanged.emit()

    port = Property(str, _get_port, _set_port, notify=portChanged)

    def _get_reuse(self):
        return self._reuse

    def _set_reuse(self, v):
        v = bool(v)
        if v != self._reuse:
            self._reuse = v
            self.reuseKeyChanged.emit()

    reuseKey = Property(bool, _get_reuse, _set_reuse, notify=reuseKeyChanged)

    def _get_status(self):
        return self._status

    def _set_status(self, v):
        v = str(v)
        if v != self._status:
            self._status = v
            try:
                self._log_line("STATUS", v)
            except Exception:
                pass
            self.statusChanged.emit()

    status = Property(str, _get_status, _set_status, notify=statusChanged)

    def _get_connected(self):
        return self._connected

    def _set_connected(self, v):
        v = bool(v)
        if v != self._connected:
            self._connected = v
            self.connectedChanged.emit()

    connected = Property(bool, _get_connected, _set_connected, notify=connectedChanged)

    def _get_busy(self):
        return self._busy

    def _set_busy(self, v):
        v = bool(v)
        if v != self._busy:
            self._busy = v
            self.busyChanged.emit()

    busy = Property(bool, _get_busy, _set_busy, notify=busyChanged)

    def _get_has_video(self):
        return self._has_video

    def _set_has_video(self, v):
        v = bool(v)
        if v != self._has_video:
            self._has_video = v
            self.hasVideoChanged.emit()

    hasVideo = Property(bool, _get_has_video, _set_has_video, notify=hasVideoChanged)

    def _get_frame_seq(self):
        return self._frame_seq

    frameSeq = Property(int, _get_frame_seq, notify=frameSeqChanged)

    def _get_phone_w(self):
        return self._phone_w

    def _get_phone_h(self):
        return self._phone_h

    phoneWidth = Property(int, _get_phone_w, notify=phoneSizeChanged)
    phoneHeight = Property(int, _get_phone_h, notify=phoneSizeChanged)

    def _get_logged_in(self):
        return self._logged_in

    def _set_logged_in(self, v):
        v = bool(v)
        if v != self._logged_in:
            self._logged_in = v
            self.loggedInChanged.emit()

    loggedIn = Property(bool, _get_logged_in, _set_logged_in,
                        notify=loggedInChanged)

    def _get_login_qr_path(self):
        return self._login_qr_path

    loginQrPath = Property(str, _get_login_qr_path, notify=loginQrChanged)

    def _get_login_qr_seq(self):
        return self._login_qr_seq

    loginQrSeq = Property(int, _get_login_qr_seq, notify=loginQrChanged)

    def _get_login_busy(self):
        return self._login_busy

    def _set_login_busy(self, v):
        v = bool(v)
        if v != self._login_busy:
            self._login_busy = v
            self.loginBusyChanged.emit()

    loginBusy = Property(bool, _get_login_busy, _set_login_busy,
                         notify=loginBusyChanged)

    def _get_cloud_text(self):
        return self._cloud_text

    cloudText = Property(str, _get_cloud_text, notify=cloudTextChanged)

    def _get_transfer_text(self):
        return self._transfer_text

    def _on_transfer_progress(self, text):
        self._transfer_text = text or "发送文件到手机"
        self.transferTextChanged.emit()
        self._set_status(self._transfer_text)

    transferText = Property(str, _get_transfer_text,
                            notify=transferTextChanged)

    # ---- worker callbacks ----
    def _log_line(self, tag, text):
        try:
            path = os.path.join(b.ROOT, "runtime", "app.log")
            with open(path, "a", encoding="utf-8") as fh:
                fh.write("%s %s %s\n" % (
                    time.strftime("%H:%M:%S"), tag, text))
        except Exception:
            pass

    def _on_login_qr(self, path, seq):
        self._login_qr_path = path
        self._login_qr_seq = int(seq)
        self._set_login_busy(True)
        self._set_status("请使用小米手机扫描二维码登录小米账号")
        self.loginQrChanged.emit()

    def _on_login_done(self, ok, msg):
        self._set_login_busy(False)
        self._set_logged_in(bool(ok))
        self._set_status(msg)
        if ok:
            try:
                b.ensure_pc_online(b.ADB_DEV)
            except Exception:
                pass
        else:
            self.errorOccurred.emit(msg)

    def _on_cloud_info(self, summary, detail):
        self._cloud_text = summary or "云空间"
        self._cloud_detail = detail or ""
        self.cloudTextChanged.emit()
        self._set_status(f"{summary}" + (f" · {detail}" if detail else ""))

    def _on_status(self, s):
        print("STATUS", s, flush=True)
        self._set_status(s)
        low = s.lower()
        if ("stream stalled" in low or "phone closed physical" in low
                or "画面已停止" in s):
            # Do not leave a frozen/glitched last frame on screen.
            self._set_has_video(False)
            self._set_connected(False)
            now = time.monotonic()
            if (self._auto_reconnects < 3
                    and now - self._last_auto_reconnect > 4.0):
                self._auto_reconnects += 1
                self._last_auto_reconnect = now
                self._set_status(f"画面已停止，正在自动重连 "
                                 f"({self._auto_reconnects}/3)…")
                QTimer.singleShot(1200, self.connectCast)

    def _on_error(self, s):
        print("ERROR", s, flush=True)
        self._log_line("ERROR", s)
        self._set_busy(False)
        self._set_connected(False)
        low = s.lower()
        if "decoder" in low or "stalled" in low:
            self._on_status("Stream stalled; " + s)
            return
        # One automatic repair attempt per click: start the phone mirror
        # activity and rescan the (possibly changed) cast port.
        if (not self._repair_attempted
                and ("auth" in low or "channel" in low
                     or "cast port" in low or "kcp port" in low
                     or "no cast" in low or "rtsp" in low)):
            self._repair_attempted = True
            self._connect_when_port = True
            self._set_status("连接失败，正在修复手机服务并重试…")
            QTimer.singleShot(300, self.repair)
            return
        if "responseofpeerport" in low or "channel create" in low:
            s = ("手机未响应妙享桌面请求。\n"
                 "请解锁手机，打开「妙享桌面」并允许屏幕共享，保持手机亮屏。"
                 "如果反复失败，请在手机上关闭再打开一次 Wi-Fi，"
                 "让互联服务重新同步，然后点击“连接”。")
        elif "auth" in low or "channel" in low:
            pc_id = os.environ.get("HYPERCONNECT_PC_ID", "Linux-PC")
            s = ("连接失败：手机未信任此电脑，或 Cast 服务未启动。\n"
                 f"请在手机端打开「妙享桌面」并允许 {pc_id}，然后重试。")
        elif "cast port" in low or "kcp port" in low or "repair" in low:
            pc_id = os.environ.get("HYPERCONNECT_PC_ID", "Linux-PC")
            s = ("未找到手机 Cast 服务。\n"
                 f"请解锁手机，打开“妙享桌面”，并在手机上允许 {pc_id}，"
                 "然后重试。")
        self._set_status(s)
        self.errorOccurred.emit(s)

    def _save_state(self):
        try:
            os.makedirs(os.path.join(b.ROOT, "runtime"), exist_ok=True)
            path = os.path.join(b.ROOT, "runtime", "ui_state.json")
            with open(path, "w", encoding="utf-8") as fh:
                json.dump({"port": self._port, "phone": self._phone}, fh)
        except Exception:
            pass

    def _on_connected(self):
        print("CONNECTED", flush=True)
        self._auto_reconnects = 0
        self._log_line("CONNECTED", "phone")
        self._save_state()
        self._set_connected(True)
        self._set_busy(False)
        self._set_status("已连接，拖动/点击控制手机")

    def _on_disconnected(self):
        self._set_connected(False)
        self._set_busy(False)

    def _on_video_reset(self):
        self._set_has_video(False)
        self._set_status("正在恢复手机画面…")

    def _on_screen_reconfig(self, w, h):
        # The phone changed orientation/resolution.  Clear the old frame so
        # a sideways/stale image is never shown as a permanent "花屏".
        self._set_has_video(False)
        if 200 <= w <= 4000 and 200 <= h <= 4000:
            self._phone_w, self._phone_h = int(w), int(h)
            self.phoneSizeChanged.emit()
        self._set_status("正在切换手机画面…")

    def _on_device_found(self, ip, port):
        if ip:
            self._set_phone(ip)

    def _on_port(self, p):
        print("PORT", p, flush=True)
        self._log_line("PORT", str(p))
        self._set_port(str(p))
        self._save_state()
        self._set_busy(False)
        self._set_status(f"已检测到 Cast 端口 {p}")
        if self._connect_when_port:
            self._connect_when_port = False
            QTimer.singleShot(600, self.connectCast)
        elif (os.environ.get("AUTO_CONNECT", "0") == "1"
                and os.environ.get("AUTO_REPAIR", "0") == "1"):
            QTimer.singleShot(4000, self.connectCast)

    def _refresh_adb(self):
        # ADB is intentionally not auto-detected.  The native path discovers
        # the phone's KCP port from the Mi account device record instead.
        b.ADB_DEV = os.environ.get("ADB_DEVICE", "")

    # ---- slots ----
    @Slot()
    def startLogin(self):
        if self._login_busy:
            if self._login_worker is not None:
                self._login_worker.refresh()
            self._set_status("正在刷新登录二维码…")
            return
        self._set_logged_in(False)
        self._login_qr_path = ""
        self._login_qr_seq += 1
        self.loginQrChanged.emit()
        try:
            os.unlink(b.LOGIN_MARKER)
        except Exception:
            pass
        self._set_login_busy(True)
        self._set_status("正在获取小米账号登录二维码…")
        self._login_worker = b.LoginWorker(self._bridge)
        self._login_worker.start()

    @Slot()
    def refreshCloud(self):
        self._set_status("正在读取小米云空间…")
        self._cloud_worker = b.CloudWorker(self._bridge)
        self._cloud_worker.start()

    @Slot()
    def sendFileToPhone(self):
        if not self._logged_in:
            self.startLogin()
            return
        try:
            from PySide6.QtWidgets import QFileDialog
            path, _ = QFileDialog.getOpenFileName(
                None, "选择要发送到手机的文件", os.path.expanduser("~"),
                "所有文件 (*)")
        except Exception as exc:
            self._set_status(f"打开文件选择器失败: {exc}")
            return
        if not path:
            return
        try:
            b.ensure_pc_online()
        except Exception:
            pass
        self._transfer_text = f"准备发送 {os.path.basename(path)}"
        self.transferTextChanged.emit()
        self._set_status(self._transfer_text)
        self._mishare_worker = b.MishareSendWorker(
            self._phone, path, self._bridge, int(self._port or 0))
        self._mishare_worker.start()

    @Slot()
    def openTransferFolder(self):
        path = os.path.join(b.ROOT, "captures")
        os.makedirs(path, exist_ok=True)
        try:
            b.ensure_pc_online()
        except Exception:
            pass
        try:
            from PySide6.QtGui import QDesktopServices
            from PySide6.QtCore import QUrl
            QDesktopServices.openUrl(QUrl.fromLocalFile(path))
            self._set_status("已打开接收目录；请从手机「小米互传」分享文件到 Linux-PC")
        except Exception as exc:
            self._set_status(f"打开目录失败: {exc}")

    @Slot()
    def openFindDevice(self):
        try:
            from PySide6.QtGui import QDesktopServices
            from PySide6.QtCore import QUrl
            QDesktopServices.openUrl(QUrl("https://i.mi.com/find"))
            self._set_status("已打开小米查找设备页面")
        except Exception as exc:
            self._set_status(f"打开查找设备失败: {exc}")

    @Slot()
    def connectCast(self):
        if not self._logged_in:
            self.startLogin()
            return
        # Start the local Lyra advertiser/sync responder before port lookup so
        # the phone has time to complete sync/onServiceOnline in parallel.
        try:
            b.ensure_pc_online()
        except Exception:
            pass
        self._refresh_adb()
        self.disconnectCast()
        self._repair_attempted = False
        try:
            port = int(self._port)
        except Exception:
            self._connect_when_port = True
            self._set_status("未设置 Cast 端口，正在自动检测…")
            self.detectPort()
            return
        tk_hex = ""
        if self._reuse and os.path.exists(b.TK_PATH):
            try:
                tk_hex = open(b.TK_PATH, "rb").read().hex()
            except Exception:
                tk_hex = ""
        self.store = b.FrameStore()
        self._last_seq = -1
        self._set_has_video(False)
        self._set_connected(False)
        self._set_busy(True)
        self._set_status("正在连接手机…")
        try:
            # The phone only creates the cast KCP server after its
            # onServiceOnline(cast) callback, which needs the PC mDNS
            # advertiser and Lyra sync responder.
            b.ensure_pc_online(b.ADB_DEV)
        except Exception:
            pass
        self._worker = b.CastWorker(self._phone, port, tk_hex, self._reuse,
                                    self.store, self._bridge)
        self._worker.start()

    @Slot()
    def disconnectCast(self):
        if self._worker:
            self._worker.stop()
            self._worker = None
        self._set_connected(False)
        self._set_busy(False)

    @Slot()
    def detectPort(self):
        try:
            b.ensure_pc_online()
        except Exception:
            pass
        self._set_busy(True)
        self._set_status("正在从小米账号读取手机 Cast 端口…")
        self._detect = b.DetectWorker(self._phone, b.ADB_DEV, self._bridge)
        self._detect.start()

    @Slot()
    def repair(self):
        # Without ADB we cannot restart the phone app.  Refresh the local
        # advertiser/sync responder and re-read the account port instead.
        self._set_busy(True)
        self._set_status("正在重启本地发现服务并重新读取端口…")
        try:
            b.ensure_pc_online()
        except Exception:
            pass
        self._connect_when_port = True
        QTimer.singleShot(1200, self.detectPort)

    @Slot()
    def repairAndConnect(self):
        self._connect_when_port = True
        self._repair_attempted = True
        self.repair()

    @Slot(int, int)
    def touchDown(self, x, y):
        if self._worker:
            self._worker.enqueue(("finger", 0, int(x), int(y), time.monotonic()))

    @Slot(int, int)
    def touchMove(self, x, y):
        if self._worker:
            self._worker.enqueue(("finger", 2, int(x), int(y), time.monotonic()))

    @Slot(int, int)
    def touchUp(self, x, y):
        if self._worker:
            self._worker.enqueue(("finger", 1, int(x), int(y), time.monotonic()))

    @Slot(int)
    def command(self, cmd):
        if self._worker:
            self._worker.enqueue(("command", int(cmd), time.monotonic()))

    @Slot(int)
    def wheel(self, delta):
        if not self._worker:
            return
        code = 19 if delta > 0 else 20
        now = time.monotonic()
        self._worker.enqueue(("key", code, True, 0, now))
        self._worker.enqueue(("key", code, False, 0, now))

    @Slot(int, bool, int, str)
    def keyEvent(self, key, down, modifiers, text):
        if not self._worker:
            return
        key = int(key)
        down = bool(down)
        shift = bool(modifiers & 0x02000000)
        ctrl = bool(modifiers & 0x04000000)
        alt = bool(modifiers & 0x08000000)
        meta = bool(modifiers & 0x10000000)
        meta_info = (1 if shift else 0) | (2 if alt else 0) | \
                    (0x1000 if ctrl else 0) | (0x10000 if meta else 0)

        txt = text or ""
        now = time.monotonic()
        if down and len(txt) == 1 and ord(txt) >= 32 and not (ctrl or alt or meta):
            self._worker.enqueue(("text", txt, now))
            return

        code = self.KEYMAP.get(key)
        if code is None and txt and txt.upper() in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
            code = 29 + (ord(txt.upper()) - ord("A"))
        if code is None and txt.isdigit():
            code = 7 + (ord(txt) - ord("0"))
        if code is None:
            return
        if down:
            self._pressed.add(code)
            self._worker.enqueue(("key", code, True, meta_info, now))
        elif code in self._pressed:
            self._pressed.discard(code)
            self._worker.enqueue(("key", code, False, meta_info, now))

    # ---- frame polling ----
    def _poll_frame(self):
        seq, data, w, h = self.store.get()
        if seq == self._last_seq:
            return
        self._last_seq = seq
        if not data or not w or not h:
            return
        self._frame_seq = seq
        self.frameSeqChanged.emit()
        if not self._has_video:
            self._set_has_video(True)
        nw, nh = (1200, 2608) if w < h else (2608, 1200)
        if (nw, nh) != (self._phone_w, self._phone_h):
            self._phone_w, self._phone_h = nw, nh
            self.phoneSizeChanged.emit()


def main():
    app = QGuiApplication(sys.argv)
    app.setApplicationName("小米互联服务")
    _icon = os.path.join(BASE, "icon.png")
    if os.path.exists(_icon):
        app.setWindowIcon(QIcon(_icon))

    controller = Controller()
    provider = PhoneImageProvider(controller)

    view = QQuickView()
    view.setTitle("小米互联服务 — 妙享桌面")
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setWidth(980)
    view.setHeight(680)
    view.setColor(QColor("#404345"))
    view.engine().addImageProvider("phone", provider)
    view.engine().rootContext().setContextProperty("backend", controller)
    view.setSource(QUrl.fromLocalFile(os.path.join(BASE, "qml", "Main.qml")))
    if view.status() == QQuickView.Status.Error:
        for e in view.errors():
            print("QML ERROR:", e.toString(), file=sys.stderr)
        return 2
    view.show()

    touch_test = os.environ.get("TOUCH_TEST", "").strip()
    if touch_test:
        def _touch_probe():
            try:
                tx, ty = (int(v) for v in touch_test.split(",", 1))
                print(f"TOUCH_TEST down {tx},{ty}", flush=True)
                controller.touchDown(tx, ty)
                QTimer.singleShot(90, lambda: (controller.touchUp(tx, ty),
                                               print("TOUCH_TEST up", flush=True)))
            except Exception as exc:
                print("TOUCH_TEST failed", repr(exc), flush=True)
        QTimer.singleShot(int(os.environ.get("TOUCH_TEST_DELAY", "12000")),
                          _touch_probe)
    swipe_test = os.environ.get("SWIPE_TEST", "").strip()
    if swipe_test:
        def _swipe_probe():
            try:
                x1, y1, x2, y2 = (int(v) for v in swipe_test.split(","))
                print(f"SWIPE_TEST down {x1},{y1} -> {x2},{y2}", flush=True)
                controller.touchDown(x1, y1)
                steps = 10
                def _step(i):
                    if i > steps:
                        controller.touchUp(x2, y2)
                        print("SWIPE_TEST up", flush=True)
                        return
                    f = i / steps
                    controller.touchMove(int(x1 + (x2 - x1) * f),
                                         int(y1 + (y2 - y1) * f))
                    QTimer.singleShot(18, lambda: _step(i + 1))
                QTimer.singleShot(30, lambda: _step(1))
            except Exception as exc:
                print("SWIPE_TEST failed", repr(exc), flush=True)
        QTimer.singleShot(int(os.environ.get("SWIPE_TEST_DELAY", "16000")),
                          _swipe_probe)
    if os.environ.get("CLOUD_TEST", "0") == "1":
        QTimer.singleShot(800, controller.refreshCloud)
    if os.environ.get("AUTO_REPAIR", "0") == "1":
        QTimer.singleShot(500, controller.repair)
    elif os.environ.get("AUTO_CONNECT", "0") == "1":
        QTimer.singleShot(300, controller.connectCast)
    shot = os.environ.get("AUTO_SHOT", "")
    if shot:
        def _shot():
            try:
                view.grabWindow().save(shot)
            finally:
                app.quit()
        QTimer.singleShot(int(os.environ.get("AUTO_SHOT_MS", "8000")), _shot)
    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())
