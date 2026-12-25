/**
 * 外接键盘（USB / 蓝牙）识别的纯逻辑。
 *
 * 背景：Web 组件的 blurOnKeyboardHideMode 在「软键盘收起」时要不要让网页输入框失焦，
 * 取决于有没有接着外接键盘。真机日志显示：用外接键盘打字时，系统先收起软键盘，
 * 之后按键才到 onInterceptKeyEvent —— 等「见到第一个按键」再切换就晚了，输入框已经被失焦。
 * 所以在组件属性求值之前，就要根据输入设备列表预判有没有外接键盘。
 *
 * 实测（MatePad 11.5 / HarmonyOS 7）：
 *   · 内建伪键盘设备（soundtrigger_input_dev / input_mt_wrapper / huawei,ts_pen /
 *     hisi_pmic_gpio_key / ponkey_on …）sources 也含 'keyboard'，但 keyboardType 是 UNKNOWN(1)；
 *   · 手写笔模拟的「M-Pencil Keyboard」keyboardType 是 HANDWRITING_PEN(4)；
 *   · 真正的 USB / 蓝牙外接键盘 keyboardType 是 ALPHABETIC_KEYBOARD(2) 或 DIGITAL_KEYBOARD(3)。
 * 因此只有「sources 含 keyboard 且类型是字母 / 数字键盘」才算外接键盘。
 */

/** keyboardType 取值（对应 @ohos.multimodalInput.inputDevice 的 KeyboardType） */
export const KB_TYPE_UNKNOWN: number = 1;
export const KB_TYPE_ALPHABETIC: number = 2;
export const KB_TYPE_DIGITAL: number = 3;
export const KB_TYPE_HANDWRITING_PEN: number = 4;

/** 该输入设备是否是一把可以打字的外接键盘 */
export function isExternalKeyboard(sources: Array<string>, keyboardType: number): boolean {
  let hasKeyboard: boolean = false;
  for (let i = 0; i < sources.length; i++) {
    if (sources[i] === 'keyboard') {
      hasKeyboard = true;
      break;
    }
  }
  if (!hasKeyboard) {
    return false;
  }
  return keyboardType === KB_TYPE_ALPHABETIC || keyboardType === KB_TYPE_DIGITAL;
}
