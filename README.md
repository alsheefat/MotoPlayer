# MotoPlayer
Real roads. Real machines. Real riding. An Android motorcycle riding simulator.

**Current state:** an engine-independent physics core with tests. There is no playable game or APK yet.

Run the tests:

    cmake -S sim -B build && cmake --build build && ctest --test-dir build --output-on-failure

See docs/ARCHITECTURE.md, docs/ROADMAP.md and docs/STATUS.md.
