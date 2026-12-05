#include <cmath>
#include <iostream>

int main()
{
    const unsigned int transfer_bytes = 8;
    const unsigned int dram_atom_bytes = 16;

    // Unsigned integer division happens before ceil() receives the value.
    const unsigned int divided_first =
        static_cast<unsigned int>(std::ceil(transfer_bytes / dram_atom_bytes));

    // Mathematical integer ceiling division.
    const unsigned int rounded_up =
        (transfer_bytes + dram_atom_bytes - 1U) / dram_atom_bytes;

    std::cout << "transfer bytes: " << transfer_bytes << '\n';
    std::cout << "DRAM atom bytes: " << dram_atom_bytes << '\n';
    std::cout << "ceil(unsigned division): " << divided_first << '\n';
    std::cout << "mathematical sector count: " << rounded_up << '\n';

    return divided_first == 0U && rounded_up == 1U ? 0 : 1;
}
