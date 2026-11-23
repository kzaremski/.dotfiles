# Speech-to-text on this machine

whisper.cpp built against Vulkan for the Radeon 890M, plus voxtype for live
dictation. Built 2026-11-19, written up 2026-11-23.

## What exists, and where

    ~/.local/opt/whisper-vulkan/bin/     7 binaries: whisper-cli, whisper-server,
                                         whisper-bench, whisper-quantize,
                                         whisper-vad-speech-segments,
                                         parakeet-cli, parakeet-quantize
    ~/.local/opt/spirv-headers/          pinned SPIRV-Headers (see below)
    ~/.local/opt/whisper-vulkan/recipe/  the build and run scripts
    ~/.local/src/whisper.cpp             source tree
    ~/.local/src/Vulkan-Headers          headers the build points at
    ~/.local/share/voxtype/models/       ggml-large-v3.bin lives here

None of this is a package, so none of it is in `packages/*.txt` and none of it
survives a rebuild. The recipe scripts originally lived in `~/.cache/`, which is
exactly the tree you clear when reclaiming disk -- they were moved under
`~/.local/opt/whisper-vulkan/recipe/` on 2026-11-23 for that reason.

## The build

    cmake -B build-vulkan -S . \
      -DCMAKE_BUILD_TYPE=Release \
      -DGGML_VULKAN=ON \
      -DBUILD_SHARED_LIBS=OFF \
      -DCMAKE_PREFIX_PATH="$SPV" \
      -DCMAKE_CXX_FLAGS="-I$SPV/include" \
      -DCMAKE_C_FLAGS="-I$SPV/include" \
      -DVulkan_INCLUDE_DIR="$SRC/Vulkan-Headers/include" \
      -DVulkan_LIBRARY=/usr/lib/libvulkan.so \
      -DCMAKE_INSTALL_PREFIX="$PREFIX" \
      -DWHISPER_BUILD_TESTS=OFF

Three things in there are load-bearing and were each learned from a failure:

- **`-DCMAKE_PREFIX_PATH` + explicit `-I` to a pinned SPIRV-Headers checkout.**
  The distro headers did not satisfy the shader compile. The build asserts
  `$SPV/include/spirv/unified1/spirv.hpp` exists before starting, so a missing
  pin fails immediately instead of halfway through.
- **`-DBUILD_SHARED_LIBS=OFF`.** Static linking is deliberate: a shared build can
  load a CPU-only ggml backend at runtime and silently transcribe on the CPU at
  a fraction of the speed, with no error. Static means a Vulkan failure is a
  failure, not a slow success.
- **Explicit `Vulkan_INCLUDE_DIR` / `Vulkan_LIBRARY`.** CMake's Vulkan discovery
  picked the wrong combination on its own.

## Running it

    whisper-cli -m <model>.bin -f <16kHz mono wav> -l en -mc 0 -osrt -otxt -of <out>

**`-mc 0` is not optional.** `--max-context 0` disables carrying decoded text
forward as context. Without it, whisper.cpp falls into a repetition loop and
emits the same phrase for minutes of audio. This is the single most common way a
transcript comes out visibly broken.

Input must be 16 kHz mono WAV. Anything else is silently mishandled or rejected
depending on the container.

## The wrapper: `transcribe`

Added 2026-11-23, matching the pattern of the other codified workflows
(`resolve-fix-audio`, `resolve-scaled`, `install-fonts`, `battery-report`).

    transcribe FILE [FILE...]          # .srt + .txt beside the input
    transcribe -o DIR -f vtt FILE      # elsewhere, other formats
    transcribe -l auto FILE            # detect language instead of forcing en
    transcribe --keep-wav FILE         # keep the 16 kHz intermediate

It handles the three things that are easy to get wrong by hand: the ffmpeg
conversion to 16 kHz mono s16le, passing `-mc 0` unconditionally, and locating
the binary and model outside PATH. Overridable by `WHISPER_BIN`,
`WHISPER_MODEL` and `WHISPER_MODEL_DIR` if the tree ever moves.

Measured on this machine: 20 s of speech transcribed in 8 s wall-clock with
`ggml-large-v3.bin` -- comfortably faster than realtime, which is the quick
check that Vulkan is actually in use rather than a silent CPU fallback. If a
run is dramatically slower than realtime, suspect the static-link point above.

## Related

[llm.md](llm.md) -- ollama/Vulkan tuning on the same GPU, and why the system
ollama unit misreports its state.
