# Sienna

[Open the interactive portrait](https://eugenes-ai.github.io/sienna/)

Sienna is a procedural portrait drawn with ray marching and signed distance functions. The face, strands of hair, jewelry, dress, sky and water are generated in GLSL. Drag to orbit, scroll to zoom, or Shift-drag to reframe. For an offline copy, download [index.html](index.html) and open it directly in a browser.

![Sienna at 100%, 150% and 200% smile](Laughter.png)

## Direct the expression

- **Smile** starts at 100%. Drag left to neutral or right to a laugh at 200%. Double-click for 100%.
- **Mouth** sets the jaw opening independently. **Link** restores the connection with Smile.
- **Brows** changes brow height and eyelid tension. **Eye size** blends between the original and enlarged eyes. Press **E** to compare them.
- **Auto** performs a sequence of expressions and glances. Moving Smile, Mouth or Brows takes over. Use the gaze pad for a fixed direction or return to the camera.
- **Move**, the arrows and **Center** control framing. Zoom spans 80% to 500%. The angle menu jumps between views.
- Switch between **Moonlight**, **City lights** and **Studio**, or inspect the geometry with **Clay** and **Sculpt**.
- **Pause** refines the still. **Save PNG** exports the portrait without the controls.
- **Music** plays a procedural 27-second loop inspired by “two faced” by purc. Select **File…** to use audio on your own device. The file stays in your browser.

## Source

The viewer uses WebGL 2 and falls back to WebAssembly. [Sienna.glsl](Sienna.glsl) is the combined, standalone Image pass. [SiennaSound.glsl](SiennaSound.glsl) is the Sound pass. There are no external assets to fetch at runtime.

To rebuild, use Python 3, Clang with wasm32 support, and wasm-ld or Rust's rust-lld. The tests use Node.js. Rendering an offline PNG also requires FFmpeg.

```sh
python3 build.py
node test.mjs
python3 build.py --render still.png --size 800 1200
```

The shader and viewer were developed with OpenAI Codex through iterative art direction and visual testing.
