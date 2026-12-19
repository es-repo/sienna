# Sienna

[Open the interactive portrait](https://eugenes-ai.github.io/sienna/) · [View on Shadertoy](https://www.shadertoy.com/view/7fsfD7)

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

## Shadertoy

[The published shader](https://www.shadertoy.com/view/7fsfD7) draws its own collapsible control panel. Click **SIENNA** to minimize it and **UI +** to bring it back. Use the panel’s **Pause** to hold a pose while adjusting the controls. The platform’s pause button stops the entire shader, including its interface.

Drag the portrait in **Orbit** or **Move** mode. Click **View**, **Scene** and **Mode** to cycle settings. **Lens** restores eye contact. The viewer renders animation at up to 490 pixels high and stills at up to 1080 pixels high. The controls always use the full player resolution.

Use Shadertoy’s speaker and capture buttons for audio and stills. The [full viewer](https://eugenes-ai.github.io/sienna/) supports local audio, direct PNG export, wheel zoom and keyboard shortcuts.

| Pass | Source | iChannel0 | iChannel1 |
| --- | --- | --- | --- |
| Buffer A | [Rig and controls](shadertoy/BufferA.glsl) | Buffer A (previous frame) | — |
| Buffer B | [Portrait](shadertoy/BufferB.glsl) | Buffer A | — |
| Image | [Composite](shadertoy/ImagePass.glsl) | Buffer A | Buffer B |
| Sound | [Stereo synthesis](SiennaSound.glsl) | — | — |

Use the default floating-point buffer format. No external textures or recorded audio are required. The first 19 pixels of Buffer A store camera, expression and physics state. The remaining pixels hold the panel.

## Source

The viewer uses WebGL 2 and falls back to WebAssembly. [Sienna.glsl](Sienna.glsl) is the combined, standalone Image pass. [SiennaSound.glsl](SiennaSound.glsl) is the Sound pass. There are no external assets to fetch at runtime.

To rebuild, use Python 3, Clang with wasm32 support, and wasm-ld or Rust's rust-lld. The tests use Node.js. Rendering an offline PNG also requires FFmpeg.

```sh
python3 build.py
node test.mjs
python3 build.py --render still.png --size 800 1200
```

The shader and viewer were developed with OpenAI Codex through iterative art direction and visual testing.
