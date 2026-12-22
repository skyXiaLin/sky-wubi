// Original tests: MIT. rime_api.h: upstream BSD license (shared/licenses/librime.txt).
#include "rime_api.h"
#include <cstring>
#include <iostream>
#include <string>
#include <filesystem>
#include <fstream>
#include <sstream>
#include <vector>
#include <algorithm>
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
  if (argc != 4 && argc != 5) { std::cerr << "engine_smoke DLL SHARED_DATA ISOLATED_USER_DATA [MAC_LUA_PLUGIN]\n"; return 2; }
  std::filesystem::create_directories(argv[3]);
#ifdef _WIN32
  SetConsoleOutputCP(CP_UTF8);
  auto lib = LoadLibraryExW(std::filesystem::u8path(argv[1]).c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
  auto get = lib ? reinterpret_cast<RimeApi*(*)()>(GetProcAddress(lib, "rime_get_api")) : nullptr;
#else
  auto lib = dlopen(argv[1], RTLD_NOW | RTLD_GLOBAL);
  if (argc == 5 && !dlopen(argv[4], RTLD_NOW | RTLD_GLOBAL)) { std::cerr << dlerror() << '\n'; return 2; }
  auto get = lib ? reinterpret_cast<RimeApi*(*)()>(dlsym(lib, "rime_get_api")) : nullptr;
#endif
  if (!get) { std::cerr << "Cannot load Rime library\n"; return 2; }
  RimeApi* api = get();
  RIME_STRUCT(RimeTraits, traits);
  traits.shared_data_dir = argv[2]; traits.user_data_dir = argv[3];
  traits.distribution_name = "Sky Wubi test"; traits.distribution_code_name = "sky-test";
  traits.distribution_version = "1.2.6"; traits.app_name = "rime.sky-test";
  const char* modules[] = {"default", "lua", nullptr}; traits.modules = modules;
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
  auto first = [&] { RIME_STRUCT(RimeContext, c); std::string s;
    if(api->get_context(session,&c)) { if(c.menu.num_candidates) s=c.menu.candidates[0].text; api->free_context(&c); } return s; };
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
  check(got && ctx.menu.num_candidates>0 && ctx.menu.candidates[0].comment && std::strlen(ctx.menu.candidates[0].comment)>0, "code hint");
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
  type("tht");check(first()=="怎么", "true three-key prefix tht prefers 怎么");
  api->process_key(session,' ',0);check(commit()=="怎么", "explicit space commits prefix completion");
  type("wqiz");check(candidate("你"), "one-edit Wubi suggestions include 你");
  api->process_key(session,0xff0d,0);check(commit()=="wqiz", "Return on fallback preserves raw code");
  type("ni");check(first()=="悄" && candidate("你"), "fallback never overrides valid mixed candidates");
  type("bianshi");check(candidate("鞭尸") && first()=="便是", "supplement preserves common Pinyin ordering");
  for(const auto& sample:std::vector<std::pair<std::string,std::string>>{
      {"woxiangshiyixiapinyinlianda","我想试一下拼音连打"},
      {"qingbangwochayixiazhegewenjian","请帮我查一下这个文件"},
      {"bangwobazhegewenjianfageita","帮我把这个文件发给他"},
      {"womenmingtianxiawusandiankaigehui","我们明天下午三点开个会"}}) {
    type(sample.first.c_str());check(first()==sample.second,"sentence: "+sample.second);
    api->process_key(session,' ',0);check(commit()==sample.second,"whole sentence commits once");
  }
  type("woxiangzaiquerenyixiamingtiandehuiyi");
  check(candidate("我想再确认一下明天的会议"),"alternative complete sentence available");
  api->process_key(session,'2',0);check(commit()=="我想再确认一下明天的会议","number selects alternative whole sentence");
  int phrase_count=0,phrase_missing=0;
  std::ifstream manifest(std::filesystem::path(argv[2])/"sky_phrase_codes.tsv");std::string line;
  while(std::getline(manifest,line)) {
    if(line.empty()||line[0]=='#') continue;
    std::istringstream row(line);std::string word,wubi,pinyin;
    std::getline(row,word,'\t');std::getline(row,wubi,'\t');std::getline(row,pinyin);
    pinyin.erase(std::remove(pinyin.begin(),pinyin.end(),' '),pinyin.end());
    type(wubi.c_str());if(!candidate(word.c_str())) ++phrase_missing;
    type(pinyin.c_str());if(!candidate(word.c_str())) ++phrase_missing;
    ++phrase_count;
  }
  check(phrase_count==289 && phrase_missing==0,"289 modern phrases: all Wubi and Pinyin first-page candidates");
  check(api->select_schema(session,"qing_pinyin_only"),"select pure Pinyin");
  type("ni");check(first()=="你"&&!candidate("悄"),"pure Pinyin excludes Wubi");
  type("dian");check(first()=="点","pure Pinyin dian prefers 点");
  type("wqiz");check(!candidate("你"),"pure Pinyin disables Wubi fuzzy fallback");
  check(api->select_schema(session,"qing_wubi_only"),"select pure Wubi");
  type("ni");check(first()=="悄"&&!candidate("你"),"pure Wubi excludes Pinyin");
  type("nihao");check(!candidate("你好"),"pure Wubi does not translate full Pinyin");
  type("tht");check(first()=="怎么","pure Wubi preserves prefix completion");
  commit(); api->destroy_session(session); api->finalize();
  bool learned = false;
  for (auto& entry : std::filesystem::recursive_directory_iterator(argv[3]))
    if(entry.path().filename().string().find(".userdb") != std::string::npos) learned = true;
  check(!learned, "default does not create learning DB");
  auto learning_file=std::filesystem::path(argv[3])/"sky_learning.yaml";
  auto write_learning=[&](bool enabled) {
    std::ofstream f(learning_file);
    std::string flag=enabled?"true":"false";
    f<<"patch:\n  translator/enable_user_dict: "<<flag
     <<"\n  translator/enable_encoder: "<<flag
     <<"\n  translator/encode_commit_history: "<<flag
     <<"\n  translator/max_phrase_length: 10\n  pinyin/enable_user_dict: "<<flag<<"\n";
  };
  for(bool enabled:{true,false}) {
    write_learning(enabled);
    for(const char* name:{"qingwubi","qingwubi_learn","qing_wubi_only","qing_wubi_only_learn","qing_pinyin_only","qing_pinyin_only_learn"})
      std::filesystem::remove(std::filesystem::path(argv[3])/"build"/(std::string(name)+".schema.yaml"));
    api->initialize(&traits);api->start_maintenance(True);api->join_maintenance_thread();
    session=api->create_session();
    RimeSchemaList list={};
    bool listed=api->get_schema_list(&list);
    check(listed && list.size==3,"learning toggle retains exactly three selectable modes");
    if(listed) api->free_schema_list(&list);
    RimeConfig config={};Bool active=False;
    bool opened=api->schema_open("qing_pinyin_only",&config);
    bool read=opened && api->config_get_bool(&config,"pinyin/enable_user_dict",&active);
    check(read && bool(active)==enabled,enabled?"learning tool patch enables pure Pinyin learning":"learning tool patch disables pure Pinyin learning");
    if(opened) api->config_close(&config);
    check(api->select_schema(session,"qing_pinyin_only"),"same pure Pinyin schema ID survives learning toggle");
    type("nihao");api->process_key(session,' ',0);check(commit()=="你好","input works after learning configuration change");
    api->destroy_session(session);api->finalize();
  }
  std::cout << checks << " checks, " << failures << " failures\n";
  return failures ? 1 : 0;
}
