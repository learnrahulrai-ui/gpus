#include <cstdint>
#include <cstdio>

int main()
{
    constexpr std::uint32_t width = 65536U;
    constexpr std::uint32_t height = 16384U;
    constexpr std::uint32_t bytes_per_element = 4U;

    const std::uint32_t element_count_32 = width * height;
    const std::uint32_t bytes_32 = element_count_32 * bytes_per_element;

    const std::uint64_t bytes_64 =
        static_cast<std::uint64_t>(width) *
        static_cast<std::uint64_t>(height) *
        static_cast<std::uint64_t>(bytes_per_element);

    std::printf("width=%u height=%u bytes_per_element=%u\n",
                width, height, bytes_per_element);
    std::printf("element_count_32=%u\n", element_count_32);
    std::printf("bytes_32=%u\n", bytes_32);
    std::printf("bytes_64=%llu\n",
                static_cast<unsigned long long>(bytes_64));

    return bytes_32 == 0U && bytes_64 == 4294967296ULL ? 0 : 1;
}
