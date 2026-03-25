# Run tests

Use `mulle-sde test` or `mulle-test test` to run the tests. Each test is
specified by a file with file extensions `.m` or `.aam`. This file
is compiled and linked with **MulleCGCairo-test**.

* rebuild the main project with `mulle-sde test craft`
* run specific test with `mulle-sde test run <testfile>`
* rerun tests with `mulle-sde test rerun`

Extension    | Description
-------------|-------------------------
`.m`, `.aam` | Test source
`.stdin`     | Command standard input
`.stdout`    | Expected command standard output


There are quite a few more options to tweak each test. 
See [mulle-test](//github.com/mulle-sde/mulle-test) for more info.


## Test Organization

- `10-first/` - Basic tests (noleak, TAO)
- `20-cairo-hello/` - Cairo "hello world" sanity test


## Dependencies

### System Dependencies Required

⚠️ **IMPORTANT**: The tests require Cairo to be installed on the system:

**Debian/Ubuntu:**
```bash
sudo apt install libcairo2-dev pkg-config
```

**macOS:**
```bash
brew install cairo pkg-config
```

**Windows (vcpkg):**
```bash
vcpkg install cairo
```

### Verifying Cairo Installation

```bash
pkg-config --cflags --libs cairo
```

Should output something like:
```
-I/usr/include/cairo -I/usr/include/pixman-1 ... -lcairo
```


## Test-Driven Development

We follow TDD principles:

1. **Write the test first** - Define expected behavior
2. **Watch it fail** - Verify the test detects the missing feature
3. **Implement the feature** - Make the test pass
4. **Refactor** - Clean up while keeping tests green


## Current Test Status

### 20-cairo-hello/simple.m

**Status:** ✅ PASSING

**Purpose:** Verifies basic project infrastructure:
- MulleCGCairo library builds correctly
- Library is linkable from tests
- Basic Objective-C runtime works

### 20-cairo-hello/hello.m

**Status:** ✅ PASSING (placeholder)

**Purpose:** Will test MulleCGCairo's CGContext API (not Cairo directly!)

**Current:** Just a placeholder that prints TODO message

**Future:** Once we implement CGFunctionTable+cairo, this will:
1. Create a CGContext with Cairo backend
2. Draw shapes using CGContext API
3. Verify the drawing worked

**Key insight:** Tests should use MulleCGCairo's API (`#import <MulleCGCairo/MulleCGCairo.h>`), 
NOT include `<cairo.h>` directly. Cairo is an implementation detail hidden inside MulleCGCairo.
