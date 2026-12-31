#include <atomic>
#include <fstream>
#include <iostream>
#include <map>
#include <vector>
#include <thread>
#include <stdexcept>
#include <format>
#include <algorithm>
#include <regex>
#include <filesystem>
#include <locale>
int main() {
  std::map<std::string, int> m{{"kite", 1}, {"sky", 2}};
  for (auto &[k, v] : m) std::cout << "   " << std::format("{:>6} {:04}\n", k, v);
  try { std::vector<int>().at(3); } catch (const std::out_of_range &e) { std::cout << "   " << "caught " << e.what() << '\n'; }
  int n = 0; { std::vector<std::jthread> t; std::atomic<int> a = 0; for (int i = 0; i < 8; i++) t.emplace_back([&] { for (int k = 0; k < 1000; k++) a++; }); t.clear(); n = a; }
  std::cout << "   " << n << ' ' << std::regex_replace("yesterday's sky", std::regex("s(k)"), "$1") << ' ' << std::filesystem::exists("/proc") << ' ' << 1.0L / 3 << '\n';
  try { std::ifstream f; f.exceptions(std::ios::failbit); f.open("/none"); } catch (const std::ios_base::failure &e) { std::cout << "   " << "failure " << e.code().message() << '\n'; }
  thread_local std::string s = "thread"; __int128 x = -7; std::cout << "   " << s << ' ' << (long)(x * 3 / 2) << '\n';
}
