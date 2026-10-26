// Original tests: MIT. rime_api.h: upstream BSD license (shared/licenses/librime.txt).
#include "rime_api.h"
#include <cstring>
#include <iostream>
#include <string>
#include <filesystem>
#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif
static int failures = 0, checks = 0;
static void check(bool ok, const std::string& name) {
  ++checks; if (!ok) ++failures;
  std::cout << (ok ? "PASS " : "FAIL ") << name << std::endl;
}
int main(int argc, char** argv) {
  if (argc != 4) { std::cerr << "engine_smoke DLL SHARED_DATA ISOLATED_USER_DATA\n"; return 2; }
  std::filesystem::create_directories(argv[3]);
#ifdef _WIN32
  SetConsoleOutputCP(CP_UTF8);
  auto lib = LoadLibraryExW(std::filesystem::u8path(argv[1]).c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
  auto get = lib ? reinterpret_cast<RimeApi*(*)()>(GetProcAddress(lib, "rime_get_api")) : nullptr;
#else
  auto lib = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
  auto get = lib ? reinterpret_cast<RimeApi*(*)()>(dlsym(lib, "rime_get_api")) : nullptr;
#endif
  if (!get) { std::cerr << "Cannot load Rime library\n"; return 2; }
  RimeApi* api = get();
  RIME_STRUCT(RimeTraits, traits);
  traits.shared_data_dir = argv[2]; traits.user_data_dir = argv[3];
  traits.distribution_name = "Sky Wubi test"; traits.distribution_code_name = "sky-test";
  traits.distribution_version = "0.1.0"; traits.app_name = "rime.sky-test";
  traits.min_log_level = 2; traits.log_dir = argv[3];
  api->setup(&traits); api->initialize(&traits);
  api->start_maintenance(True); api->join_maintenance_thread();
  auto session = api->create_session();
  check(session != 0, "create session");
  check(api->select_schema(session, "qingwubi"), "select default non-learning schema");
  auto reset = [&] { api->clear_composition(session); api->set_option(session, "ascii_mode", False); };
  auto type = [&](const char* s) { reset(); for (; *s; ++s) api->process_key(session, *s, 0); };
  auto candidate = [&](const char* text) {
    RIME_STRUCT(RimeContext, ctx); bool found = false;
    if (api->get_context(session, &ctx)) {
      for (int i=0; i<ctx.menu.num_candidates; ++i)
        if (ctx.menu.candidates[i].text && std::string(ctx.menu.candidates[i].text) == text) found = true;
      api->free_context(&ctx);
    }
    return found;
  };
  auto commit = [&] { RIME_STRUCT(RimeCommit, c); std::string s;
    if (api->get_commit(session, &c)) { if(c.text) s=c.text; api->free_commit(&c); } return s; };
  type("wqiy"); check(candidate("你"), "86 Wubi wqiy -> 你");
  api->process_key(session, ' ', 0); check(commit()=="你", "space commits Wubi");
  type("nihao"); check(candidate("你好"), "Pinyin nihao -> 你好");
  api->process_key(session, ' ', 0); check(commit()=="你好", "space commits phrase");
  type("lvse"); check(candidate("绿色"), "Pinyin v umlaut");
  type("wqvb"); check(candidate("你好"), "Wubi phrase wqvb -> 你好");
  type("ni"); check(candidate("你"), "mixed candidate list");
  RIME_STRUCT(RimeContext, ctx);
  bool got = api->get_context(session, &ctx);
  check(got && ctx.menu.page_size==7 && ctx.menu.num_candidates>1, "7 item page");
  check(got && ctx.menu.candidates[0].comment && std::strlen(ctx.menu.candidates[0].comment)>0, "code hint");
  if(got) api->free_context(&ctx);
  api->process_key(session, '=', 0); got = api->get_context(session, &ctx);
  check(got && ctx.menu.page_no==1, "equal next page"); if(got) api->free_context(&ctx);
  api->process_key(session, '-', 0); got = api->get_context(session, &ctx);
  check(got && ctx.menu.page_no==0, "minus previous page"); if(got) api->free_context(&ctx);
  type("nihao"); api->process_key(session, 0xff08, 0);
  check(std::string(api->get_input(session))=="niha", "Backspace");
  api->process_key(session, 0xff1b, 0);
  check(std::strlen(api->get_input(session))==0, "Esc cancels");
  type("nihao"); api->process_key(session, 0xff0d, 0);
  check(commit()=="nihao", "Enter commits raw code");
  reset();
  api->process_key(session, 0xffe1, 1); api->process_key(session, 0xffe1, (1<<30));
  check(api->get_option(session, "ascii_mode"), "left Shift to English");
  api->process_key(session, 0xffe2, 1); api->process_key(session, 0xffe2, (1<<30));
  check(!api->get_option(session, "ascii_mode"), "right Shift to Chinese");
  type("nihao"); api->process_key(session, 0xffe1, 1); api->process_key(session, 0xffe1, (1<<30));
  check(api->get_option(session, "ascii_mode") && commit()=="nihao", "Shift during composition commits raw");
  reset();
  api->process_key(session, 0xffe1, 1); api->process_key(session, 'A', 1);
  api->process_key(session, 0xffe1, (1<<30));
  check(!api->get_option(session, "ascii_mode"), "Shift chord does not toggle language");
  commit(); api->destroy_session(session); api->finalize();
  bool learned = false;
  for (auto& entry : std::filesystem::recursive_directory_iterator(argv[3]))
    if(entry.path().filename().string().find(".userdb") != std::string::npos) learned = true;
  check(!learned, "default does not create learning DB");
  std::cout << checks << " checks, " << failures << " failures\n";
  return failures ? 1 : 0;
}
