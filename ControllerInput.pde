import com.sun.jna.*;
import com.sun.jna.win32.*;

public interface XInputLib extends StdCallLibrary {
  XInputLib INSTANCE = load();
  static XInputLib load() {
    try {
      return Native.load("xinput1_4", XInputLib.class);
    } catch (Throwable t1) {
      try {
        return Native.load("xinput9_1_0", XInputLib.class);
      } catch (Throwable t2) {
        return null;
      }
    }
  }
  int XInputGetState(int dwUserIndex, byte[] pState);
  int XInputSetState(int dwUserIndex, byte[] pVibration);
}

public interface WinmmLib extends StdCallLibrary {
  WinmmLib INSTANCE = load();
  static WinmmLib load() {
    try {
      return Native.load("winmm", WinmmLib.class);
    } catch (Throwable t) {
      return null;
    }
  }
  int joyGetPosEx(int uJoyID, int[] pji);
}

class ControllerState {
  // Bitmask tombol standar XInput (8BitDo Ultimate 2C)
  static final int BTN_DPAD_UP    = 0x0001;
  static final int BTN_DPAD_DOWN  = 0x0002;
  static final int BTN_DPAD_LEFT  = 0x0004;
  static final int BTN_DPAD_RIGHT = 0x0008;
  static final int BTN_START      = 0x0010;
  static final int BTN_BACK       = 0x0020;
  static final int BTN_L3         = 0x0040;
  static final int BTN_R3         = 0x0080;
  static final int BTN_LB         = 0x0100;
  static final int BTN_RB         = 0x0200;
  static final int BTN_A          = 0x1000;
  static final int BTN_B          = 0x2000;
  static final int BTN_X          = 0x4000;
  static final int BTN_Y          = 0x8000;

  boolean connected = false;
  boolean isXInput = false;
  int activeSlot = -1;
  String deviceLabel = "Keyboard + Mouse";

  float lt = 0, rt = 0;
  float lx = 0, ly = 0;
  float rx = 0, ry = 0;
  int buttons = 0;
  int prevButtons = 0;

  // Pemetaan pedal dari controller (0.0 - 1.0)
  float gas = 0;
  float brake = 0;
  float clutch = 0;
  boolean clutchOnLT = true; // true: LT = Kopling, LeftStickY = Rem; false: LT = Rem, LeftStickY = Kopling

  private byte[] xiState = new byte[16];
  private byte[] xiVib = new byte[4];
  private int[] joyInfo = new int[13];
  private int lastLeftVib = -1;
  private int lastRightVib = -1;
  private int vibCooldown = 0;

  void poll() {
    prevButtons = buttons;
    connected = false;
    isXInput = false;
    activeSlot = -1;
    lt = rt = lx = ly = rx = ry = 0;
    buttons = 0;

    if (pollXInput()) {
      connected = true;
      isXInput = true;
      deviceLabel = "8BitDo / XInput #" + (activeSlot + 1);
    } else if (pollWinmm()) {
      connected = true;
      isXInput = false;
      deviceLabel = "USB/BT Gamepad #" + (activeSlot + 1);
    } else {
      deviceLabel = "Keyboard + Mouse";
      lastLeftVib = -1;
      lastRightVib = -1;
    }

    if (connected) {
      gas = rt;
      if (clutchOnLT) {
        clutch = max(lt, isDown(BTN_LB) ? 1.0 : 0.0);
        brake = max(abs(ly), isDown(BTN_B) ? 1.0 : 0.0);
      } else {
        brake = max(lt, isDown(BTN_B) ? 1.0 : 0.0);
        clutch = max(abs(ly), isDown(BTN_LB) ? 1.0 : 0.0);
      }
    } else {
      gas = brake = clutch = 0;
    }
  }

  private boolean pollXInput() {
    if (XInputLib.INSTANCE == null) return false;
    for (int i = 0; i < 4; i++) {
      if (XInputLib.INSTANCE.XInputGetState(i, xiState) == 0) {
        activeSlot = i;
        buttons = (xiState[4] & 0xFF) | ((xiState[5] & 0xFF) << 8);
        lt = normTrigger(xiState[6] & 0xFF);
        rt = normTrigger(xiState[7] & 0xFF);
        lx = normStick((short) ((xiState[8] & 0xFF) | (xiState[9] << 8)));
        ly = normStick((short) ((xiState[10] & 0xFF) | (xiState[11] << 8)));
        rx = normStick((short) ((xiState[12] & 0xFF) | (xiState[13] << 8)));
        ry = normStick((short) ((xiState[14] & 0xFF) | (xiState[15] << 8)));
        return true;
      }
    }
    return false;
  }

  // Fallback DirectInput/Bluetooth gamepad via Windows winmm.dll
  private boolean pollWinmm() {
    if (WinmmLib.INSTANCE == null) return false;
    for (int i = 0; i < 4; i++) {
      joyInfo[0] = 52;
      joyInfo[1] = 0xFF;
      if (WinmmLib.INSTANCE.joyGetPosEx(i, joyInfo) == 0) {
        activeSlot = i;
        lx = normWinmmAxis(joyInfo[2]);
        ly = -normWinmmAxis(joyInfo[3]);
        // Beberapa mode DInput memakai Z (joyInfo[4]) atau V/U untuk trigger
        float zAxis = normWinmmAxis(joyInfo[4]);
        rt = max(0, -zAxis);
        lt = max(0, zAxis);
        rx = normWinmmAxis(joyInfo[6]);
        ry = -normWinmmAxis(joyInfo[5]);

        int rawBtn = joyInfo[8];
        if ((rawBtn & 0x01) != 0) buttons |= BTN_A;
        if ((rawBtn & 0x02) != 0) buttons |= BTN_B;
        if ((rawBtn & 0x04) != 0) buttons |= BTN_X;
        if ((rawBtn & 0x08) != 0) buttons |= BTN_Y;
        if ((rawBtn & 0x10) != 0) buttons |= BTN_LB;
        if ((rawBtn & 0x20) != 0) buttons |= BTN_RB;
        if ((rawBtn & 0x40) != 0) buttons |= BTN_BACK;
        if ((rawBtn & 0x80) != 0) buttons |= BTN_START;

        int pov = joyInfo[10];
        if (pov >= 0 && pov < 36000) {
          if (pov == 0 || pov == 4500 || pov == 31500) buttons |= BTN_DPAD_UP;
          if (pov >= 13500 && pov <= 22500) buttons |= BTN_DPAD_DOWN;
          if (pov >= 22500 && pov <= 31500) buttons |= BTN_DPAD_LEFT;
          if (pov >= 4500 && pov <= 13500) buttons |= BTN_DPAD_RIGHT;
        }
        return true;
      }
    }
    return false;
  }

  boolean isDown(int mask) {
    return (buttons & mask) != 0;
  }

  boolean justPressed(int mask) {
    return (buttons & mask) != 0 && (prevButtons & mask) == 0;
  }

  void setRumble(float leftMotor, float rightMotor) {
    if (!connected || !isXInput || XInputLib.INSTANCE == null || activeSlot < 0) return;
    int lVal = int(constrain(leftMotor, 0, 1) * 65535);
    int rVal = int(constrain(rightMotor, 0, 1) * 65535);
    if (vibCooldown > 0 && !(lVal == 0 && rVal == 0)) {
      vibCooldown--;
      return;
    }
    if (abs(lVal - lastLeftVib) < 1200 && abs(rVal - lastRightVib) < 1200 && !(lVal == 0 && lastLeftVib != 0)) {
      return;
    }
    lastLeftVib = lVal;
    lastRightVib = rVal;
    vibCooldown = 2;

    xiVib[0] = (byte) (lVal & 0xFF);
    xiVib[1] = (byte) ((lVal >> 8) & 0xFF);
    xiVib[2] = (byte) (rVal & 0xFF);
    xiVib[3] = (byte) ((rVal >> 8) & 0xFF);
    XInputLib.INSTANCE.XInputSetState(activeSlot, xiVib);
  }

  void stopRumble() {
    vibCooldown = 0;
    lastLeftVib = -1;
    lastRightVib = -1;
    if (isXInput && XInputLib.INSTANCE != null && activeSlot >= 0) {
      xiVib[0] = xiVib[1] = xiVib[2] = xiVib[3] = 0;
      XInputLib.INSTANCE.XInputSetState(activeSlot, xiVib);
    }
  }

  private float normTrigger(int raw) {
    if (raw <= 5) return 0.0;
    return constrain((raw - 5) / 250.0, 0.0, 1.0);
  }

  private float normStick(short raw) {
    float v = raw / 32767.0;
    float dead = 0.08;
    if (abs(v) < dead) return 0.0;
    return constrain((abs(v) - dead) / (1.0 - dead), 0.0, 1.0) * (v < 0 ? -1.0 : 1.0);
  }

  private float normWinmmAxis(int raw) {
    float v = (raw - 32767.5) / 32767.5;
    if (abs(v) < 0.09) return 0.0;
    return constrain((abs(v) - 0.09) / 0.91, 0.0, 1.0) * (v < 0 ? -1.0 : 1.0);
  }
}
