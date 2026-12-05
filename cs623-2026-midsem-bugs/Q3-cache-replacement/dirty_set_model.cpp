#include <array>
#include <iomanip>
#include <iostream>

int main()
{
    constexpr unsigned int sets = 8;
    constexpr unsigned int ways = 4;
    constexpr unsigned int total_lines = sets * ways;
    constexpr unsigned int selected_set = 0;
    constexpr unsigned int write_threshold_percent = 25;

    std::array<std::array<bool, ways>, sets> dirty{};
    for (unsigned int way = 0; way < ways; ++way) {
        dirty[selected_set][way] = true;
    }

    unsigned int dirty_lines_in_tag_array = 0;
    for (const auto &set : dirty) {
        for (bool line_is_dirty : set) {
            if (line_is_dirty) ++dirty_lines_in_tag_array;
        }
    }

    const float dirty_percent =
        static_cast<float>(dirty_lines_in_tag_array) * 100.0F /
        static_cast<float>(total_lines);

    unsigned int eligible_victims = 0;
    for (unsigned int way = 0; way < ways; ++way) {
        const bool line_is_dirty = dirty[selected_set][way];
        const bool eligible =
            !line_is_dirty ||
            dirty_percent >= static_cast<float>(write_threshold_percent);
        if (eligible) ++eligible_victims;
    }

    std::cout << "tag-array dirty lines: " << dirty_lines_in_tag_array
              << " / " << total_lines << '\n';
    std::cout << "tag-array dirty percentage: "
              << std::fixed << std::setprecision(1) << dirty_percent << "%\n";
    std::cout << "selected set dirty lines: " << ways << " / " << ways << '\n';
    std::cout << "write threshold: " << write_threshold_percent << "%\n";
    std::cout << "eligible victims in selected set: " << eligible_victims << '\n';

    if (eligible_victims == 0) {
        std::cout << "probe result: RESERVATION_FAIL (no eligible victim)\n";
    }

    return eligible_victims == 0 ? 0 : 1;
}
