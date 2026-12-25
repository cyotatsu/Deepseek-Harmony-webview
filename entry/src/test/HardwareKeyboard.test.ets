import { describe, it, expect } from '@ohos/hypium';
import { KB_TYPE_UNKNOWN, KB_TYPE_ALPHABETIC, KB_TYPE_DIGITAL, KB_TYPE_HANDWRITING_PEN,
  isExternalKeyboard } from '../main/ets/common/HardwareKeyboard';

/**
 * 外接键盘识别的本地单元测试。
 *
 * 判据直接决定 blurOnKeyboardHideMode 是 BLUR 还是 SILENT：
 * 漏判 → 外接键盘敲第一个键时重命名被退出；误判 → 没接键盘也恒 SILENT，回到「点图片弹键盘」。
 */
export default function hardwareKeyboardTest() {
  describe('external keyboard detection', () => {
    it('accepts_alphabetic_and_digital_keyboards', 0, () => {
      expect(isExternalKeyboard(['keyboard'], KB_TYPE_ALPHABETIC)).assertTrue();
      expect(isExternalKeyboard(['keyboard', 'mouse'], KB_TYPE_DIGITAL)).assertTrue();
    });

    it('rejects_builtin_pseudo_keyboards_reporting_unknown_type', 0, () => {
      expect(isExternalKeyboard(['keyboard'], KB_TYPE_UNKNOWN)).assertFalse();
      expect(isExternalKeyboard(['keyboard', 'touchscreen'], KB_TYPE_UNKNOWN)).assertFalse();
    });

    it('rejects_the_stylus_handwriting_pen', 0, () => {
      expect(isExternalKeyboard(['keyboard'], KB_TYPE_HANDWRITING_PEN)).assertFalse();
    });

    it('rejects_devices_without_the_keyboard_source', 0, () => {
      expect(isExternalKeyboard(['touchscreen'], KB_TYPE_ALPHABETIC)).assertFalse();
      expect(isExternalKeyboard(['mouse'], KB_TYPE_DIGITAL)).assertFalse();
      expect(isExternalKeyboard([], KB_TYPE_ALPHABETIC)).assertFalse();
    });
  });
}
