/**
  * @file test.cpp
  * @brief Minimal test driver for the tcmake libproject template.
 **/
#include "mylib/mylib.h"

#include <iostream>

int main()
{
    const std::string msg = mylib::hello();
    std::cout << msg << std::endl;
    return (msg.empty() ? 1 : 0);
}
