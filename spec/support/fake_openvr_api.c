// spec で libopenvr_api.so の代わりに読ませる、SteamVR の偽物。
//
// OpenVROverlay が呼ぶ関数だけを持つ。FnTable の中の位置は、Crystal 側の構造体から求めて -D で渡す。
// 動きは外から見える変数で切り替える。spec は同じファイルを dlopen して、変数を名前から探す。
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

// FindOverlay が返すエラー。0 なら見つかったことにする。
int fake_find_error = 0;
// 1 にすると、次の PollNextEvent が終了のイベントを 1 つ返す。
int fake_quit_pending = 0;
// 呼ばれた回数。
int fake_finds = 0;
int fake_destroys = 0;
int fake_acknowledges = 0;
int fake_shutdowns = 0;

static void *system_table[SYSTEM_TABLE_SIZE];
static void *overlay_table[OVERLAY_TABLE_SIZE];

static bool poll_next_event(void *event, uint32_t size) {
  if (!fake_quit_pending) return false;
  fake_quit_pending = 0;
  memset(event, 0, size);
  *(uint32_t *)event = 700; // VREvent_Quit
  return true;
}

static void acknowledge_quit_exiting(void) { fake_acknowledges++; }

static int find_overlay(const char *key, uint64_t *handle) {
  (void)key;
  fake_finds++;
  if (fake_find_error) return fake_find_error;
  *handle = 1;
  return 0;
}

static int create_dashboard_overlay(const char *key, const char *name, uint64_t *main_handle, uint64_t *thumbnail_handle) {
  (void)key;
  (void)name;
  *main_handle = 1;
  *thumbnail_handle = 2;
  return 0;
}

static int set_overlay_width_in_meters(uint64_t handle, float width) {
  (void)handle;
  (void)width;
  return 0;
}

static int hide_overlay(uint64_t handle) {
  (void)handle;
  return 0;
}

static int destroy_overlay(uint64_t handle) {
  (void)handle;
  fake_destroys++;
  return 0;
}

static bool is_overlay_visible(uint64_t handle) {
  (void)handle;
  return false;
}

uintptr_t VR_InitInternal2(int *error, int type, const char *startup_info) {
  (void)type;
  (void)startup_info;
  system_table[SYSTEM_POLL_NEXT_EVENT] = poll_next_event;
  system_table[SYSTEM_ACKNOWLEDGE_QUIT_EXITING] = acknowledge_quit_exiting;
  overlay_table[OVERLAY_FIND_OVERLAY] = find_overlay;
  overlay_table[OVERLAY_DESTROY_OVERLAY] = destroy_overlay;
  overlay_table[OVERLAY_SET_OVERLAY_WIDTH_IN_METERS] = set_overlay_width_in_meters;
  overlay_table[OVERLAY_HIDE_OVERLAY] = hide_overlay;
  overlay_table[OVERLAY_IS_OVERLAY_VISIBLE] = is_overlay_visible;
  overlay_table[OVERLAY_CREATE_DASHBOARD_OVERLAY] = create_dashboard_overlay;
  *error = 0;
  return 1;
}

void VR_ShutdownInternal(void) { fake_shutdowns++; }

bool VR_IsInterfaceVersionValid(const char *version) {
  (void)version;
  return true;
}

void *VR_GetGenericInterface(const char *version, int *error) {
  *error = 0;
  return strstr(version, "IVRSystem") ? (void *)system_table : (void *)overlay_table;
}
