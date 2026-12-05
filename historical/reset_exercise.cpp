// Educational state-machine exercise, NOT a reconstruction of proprietary Windows code.
// Build: c++ -std=c++17 -Wall -Wextra -pedantic reset_exercise.cpp -o reset_exercise
#include <array>
#include <iostream>
#include <optional>
struct Case { unsigned submitted; unsigned completed; bool reset; bool restored; bool expected_accept; };
// Model contract (not WDDM specification): after a reset, state restoration is
// required before accepting new work. A completion count may not exceed submissions.
// Test numbers are synthetic, not real GPU measurements.
std::optional<bool> can_accept(const Case& c) {
    (void)c;
    // TODO: Evaluate each test by hand. Leave the rejection conditions to the trainee.
    return std::nullopt;
}
int main() {
    const std::array<Case,5> tests{{
        {17,16,false,true,true},
        {17,16,true,false,false},
        {17,16,true,true,true},
        {17,18,false,true,false},
        {0,0,false,true,true}
    }};
    int pending=0, failed=0;
    for (const Case& t: tests) {
        const auto got=can_accept(t);
        if (!got) { ++pending; continue; }
        if (*got!=t.expected_accept) ++failed;
    }
    std::cout<<"pending="<<pending<<" failed="<<failed<<'\n';
    return pending || failed ? 1 : 0;
}
