// Educational user-space model only; NOT the 2019 VGEM driver or a kernel reproducer.
// Build: c++ -std=c++17 -Wall -Wextra -pedantic ownership_exercise.cpp -o ownership_exercise
#include <iostream>
#include <array>
#include <optional>
struct State { int refs; int destroys; bool valid; };
struct Case { bool handle_ok; State expected; };
// Initial creator reference=1. Successful handle creation owns one additional
// reference. Failed handle creation owns zero additional references.
// Success: expected live handle refs=1; failed creation: expected live refs=0.
// Addresses in the worksheet are symbolic, not actual allocations.
std::optional<State> finish_create(bool handle_ok) {
    (void)handle_ok;
    // TODO: Trace success and allocation failure separately.
    // TODO: Implement the ownership transitions without a second destruction.
    return std::nullopt;
}
int main() {
    const std::array<Case,2> tests{{{true,{1,0,true}},{false,{0,1,false}}}};
    int pending=0, failed=0;
    for (const Case& t: tests) {
        const auto got=finish_create(t.handle_ok);
        if (!got) { ++pending; continue; }
        const State& e=t.expected;
        if (got->refs!=e.refs || got->destroys!=e.destroys || got->valid!=e.valid)
            ++failed;
    }
    std::cout<<"pending="<<pending<<" failed="<<failed<<'\n';
    return pending || failed ? 1 : 0;
}
