import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { clampTextZoom, TEXT_ZOOM_DEFAULT } from './FontZoom';

const DOMAIN = 0x0001;
const TAG = 'DeepSeekUiPrefs';

/** 应用界面偏好存储：刷新按钮位置、「长按可拖动」提示是否已展示 */
const STORE_NAME: string = 'deepseek_ui';
const KEY_BTN_DX: string = 'refresh_btn_dx';
const KEY_BTN_DY: string = 'refresh_btn_dy';
const KEY_HINT_SHOWN: string = 'refresh_btn_hint_shown';
const KEY_REFRESH_ENABLED: string = 'refresh_btn_enabled';
const KEY_REFRESH_CONFIRM_SKIPPED: string = 'refresh_confirm_skipped';
/**
 * 悬浮按钮上次是否处于「贴边」状态。
 *
 * 用途：重载后恢复位置时，只有上次确实贴边才重新贴边；
 * 若用户把按钮停在中间（自由悬停），重载后也应停在中间。
 */
const KEY_BTN_SNAPPED: string = 'refresh_btn_snapped';
/** 左右贴边时是否半隐藏（默认 true：只露一小半，省屏幕空间） */
const KEY_FAB_HIDE_ON_SNAP: string = 'fab_hide_on_snap';
/** 是否启用空闲自动吸附（默认 true：停在边缘附近一段时间后自动贴边） */
const KEY_FAB_AUTO_SNAP: string = 'fab_auto_snap';
/**
 * 网页文字缩放百分比。
 *
 * 必须持久化：这是「显示偏好」，重开应用若被重置为 100%，
 * 用户每次都得重新调一遍。读取时按 FontZoom 的区间夹取，防止旧版本写坏的值。
 */
const KEY_TEXT_ZOOM: string = 'web_text_zoom';
/**
 * 上次退出时网页是深色主题（true）。用途：应用重新加载时**先按上次的状态渲染**
 * 悬浮球，等探测到真实主题再纠正 —— 否则每次冷启动都会先闪一下浅色。
 */
const KEY_WEB_DARK: string = 'web_dark';

/** 「显示优化」开关（公式补渲染 / 表格修复 / 排版兜底 CSS），默认开启 */
const KEY_DISPLAY_FIX: string = 'web_display_fix';
/** 上次见到的外接键盘设备 id（-1 = 无）。冷启动时该设备还在，就预先按「外接键盘」处理 */
const KEY_HW_KEYBOARD_ID: string = 'hardware_keyboard_id';

function openStore(context: common.Context): preferences.Preferences | null {
  try {
    return preferences.getPreferencesSync(context, { name: STORE_NAME });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to open preferences store');
    return null;
  }
}

/**
 * 读取刷新按钮的拖拽位移，返回 [dx, dy]。
 * 读取失败或从未保存过时返回 [0, 0]，即默认的右下角位置。
 */
export function loadRefreshButtonOffset(context: common.Context): number[] {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return [0, 0];
  }
  try {
    const dx: number = store.getSync(KEY_BTN_DX, 0) as number;
    const dy: number = store.getSync(KEY_BTN_DY, 0) as number;
    return [dx, dy];
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to load refresh button offset');
    return [0, 0];
  }
}

/** 保存刷新按钮的拖拽位移（拖动结束时调用） */
export function saveRefreshButtonOffset(context: common.Context, dx: number, dy: number): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_BTN_DX, dx);
    store.putSync(KEY_BTN_DY, dy);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush refresh button offset');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save refresh button offset');
  }
}

/**
 * 「长按可拖动」提示是否已经展示过。
 * 读取失败时返回 true（当作已展示），宁可不提示，也不要在每次启动时反复打扰用户。
 */
export function isRefreshHintShown(context: common.Context): boolean {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return true;
  }
  try {
    return store.getSync(KEY_HINT_SHOWN, false) as boolean;
  } catch (err) {
    return true;
  }
}

/** 标记「长按可拖动」提示已展示 */
export function markRefreshHintShown(context: common.Context): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_HINT_SHOWN, true);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush refresh hint flag');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to mark refresh hint shown');
  }
}

/** 刷新按钮是否启用（设置面板里的开关）。读取失败时按启用处理。 */
export function isRefreshButtonEnabled(context: common.Context): boolean {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return true;
  }
  try {
    return store.getSync(KEY_REFRESH_ENABLED, true) as boolean;
  } catch (err) {
    return true;
  }
}

/** 保存刷新按钮的启用状态 */
export function setRefreshButtonEnabled(context: common.Context, enabled: boolean): void {  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_REFRESH_ENABLED, enabled);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush refresh button enabled flag');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save refresh button enabled flag');
  }
}

/**
 * 用户是否已勾选「不再显示」刷新确认弹窗。
 * 读取失败返回 false（照常提示），宁可多问一次，也不要静默跳过。
 */
export function isRefreshConfirmSkipped(context: common.Context): boolean {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return false;
  }
  try {
    return store.getSync(KEY_REFRESH_CONFIRM_SKIPPED, false) as boolean;
  } catch (err) {
    return false;
  }
}

/** 保存「不再显示刷新确认」的选择 */
export function setRefreshConfirmSkipped(context: common.Context, skipped: boolean): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_REFRESH_CONFIRM_SKIPPED, skipped);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush refresh confirm skipped flag');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save refresh confirm skipped flag');
  }
}

/**
 * 读取悬浮按钮上次是否处于贴边状态。
 * 读取失败时返回 true（按贴边处理），与默认位置一致。
 */
export function loadRefreshButtonSnapped(context: common.Context): boolean {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return true;
  }
  try {
    return store.getSync(KEY_BTN_SNAPPED, true) as boolean;
  } catch (err) {
    return true;
  }
}

/** 保存悬浮按钮的贴边状态（拖动松手时调用） */
export function setRefreshButtonSnapped(context: common.Context, snapped: boolean): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_BTN_SNAPPED, snapped);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush floating button snapped flag');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save floating button snapped flag');
  }
}

/**
 * 左右贴边时是否半隐藏。读取失败按 true（与历史行为一致）。
 */
export function isFloatingHideOnSnap(context: common.Context): boolean {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return true;
  }
  try {
    return store.getSync(KEY_FAB_HIDE_ON_SNAP, true) as boolean;
  } catch (err) {
    return true;
  }
}

/** 保存「贴边半隐藏」开关 */
export function setFloatingHideOnSnap(context: common.Context, enabled: boolean): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_FAB_HIDE_ON_SNAP, enabled);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush floating hide-on-snap flag');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save floating hide-on-snap flag');
  }
}

/**
 * 是否启用空闲自动吸附。读取失败按 true（与历史行为一致）。
 */
export function isFloatingAutoSnap(context: common.Context): boolean {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return true;
  }
  try {
    return store.getSync(KEY_FAB_AUTO_SNAP, true) as boolean;
  } catch (err) {
    return true;
  }
}

/** 保存「空闲自动吸附」开关 */
export function setFloatingAutoSnap(context: common.Context, enabled: boolean): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_FAB_AUTO_SNAP, enabled);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush floating auto-snap flag');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save floating auto-snap flag');
  }
}

/**
 * 读取网页文字缩放百分比。
 *
 * 读取失败或从未保存过时返回 100（内核默认）。读到越界值时按区间夹取 ——
 * 存储里的值可能是旧版本、也可能被外部写坏，直接透传给内核会被它拒绝或挤坏布局。
 */
export function loadTextZoom(context: common.Context): number {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return TEXT_ZOOM_DEFAULT;
  }
  try {
    const value: number = store.getSync(KEY_TEXT_ZOOM, TEXT_ZOOM_DEFAULT) as number;
    return clampTextZoom(value);
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to load text zoom');
    return TEXT_ZOOM_DEFAULT;
  }
}

/** 保存网页文字缩放百分比（滑块落定 / 点恢复默认时调用） */
export function saveTextZoom(context: common.Context, zoom: number): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_TEXT_ZOOM, clampTextZoom(zoom));
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush text zoom');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save text zoom');
  }
}

/**
 * 读取「上次退出时网页是否为深色」。
 *
 * 从未保存过时返回 false（默认浅色）——这是需求里的默认值：新装 / 清数据后
 * 悬浮球先按浅色渲染。
 */
export function loadWebDark(context: common.Context): boolean {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return false;
  }
  try {
    return store.getSync(KEY_WEB_DARK, false) as boolean;
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to load web dark flag');
    return false;
  }
}

/**
 * 读取「显示优化」开关。
 *
 * 默认 true：这些修复只在站点自己渲染失败时生效，正常情况下用户看不到差别；
 * 关掉即可回到站点原始渲染（用于排查「是不是优化导致的」）。
 */
export function loadDisplayFix(context: common.Context): boolean {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return true;
  }
  try {
    return store.getSync(KEY_DISPLAY_FIX, true) as boolean;
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to load display fix flag');
    return true;
  }
}

/** 保存「显示优化」开关 */
export function saveDisplayFix(context: common.Context, enabled: boolean): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_DISPLAY_FIX, enabled);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush display fix flag');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save display fix flag');
  }
}

/** 保存「网页当前是否为深色」，供下次启动先按它渲染 */
export function saveWebDark(context: common.Context, dark: boolean): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_WEB_DARK, dark);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush web dark flag');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save web dark flag');
  }
}

/** 读取上次记录的外接键盘设备 id（-1 = 没有记录） */
export function loadHardwareKeyboardId(context: common.Context): number {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return -1;
  }
  try {
    const v: number = store.getSync(KEY_HW_KEYBOARD_ID, -1) as number;
    return v >= 0 ? v : -1;
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to load hardware keyboard id');
    return -1;
  }
}

/** 保存外接键盘设备 id（-1 = 清零） */
export function saveHardwareKeyboardId(context: common.Context, id: number): void {
  const store: preferences.Preferences | null = openStore(context);
  if (!store) {
    return;
  }
  try {
    store.putSync(KEY_HW_KEYBOARD_ID, id);
    store.flush().catch(() => {
      hilog.warn(DOMAIN, TAG, 'Failed to flush hardware keyboard id');
    });
  } catch (err) {
    hilog.warn(DOMAIN, TAG, 'Failed to save hardware keyboard id');
  }
}
