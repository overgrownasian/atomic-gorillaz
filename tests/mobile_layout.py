"""Notch/DPR/rotation regression checks against the real exported Godot canvas."""
import asyncio
import json
import sys
from pathlib import Path
from playwright.async_api import async_playwright

OUT = Path(__file__).resolve().parents[1] / 'build' / 'checks'
OUT.mkdir(parents=True, exist_ok=True)

async def run():
    async with async_playwright() as p:
        browser = await p.chromium.launch(executable_path='/usr/bin/chromium', headless=True,
            args=['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        results = []
        cases = [
            ('small-phone', 320, 568, 2, [0, 0, 20, 0]),
            ('small-landscape', 568, 320, 2, [0, 0, 0, 0]),
            ('notched-landscape', 844, 390, 3, [0, 47, 21, 47]),
            ('large-notched', 956, 440, 3, [0, 62, 21, 62]),
        ]
        if len(sys.argv) > 1:
            cases = [case for case in cases if case[0] in sys.argv[1:]]
        for name, width, height, dpr, safe in cases:
            context = await browser.new_context(viewport={'width': width, 'height': height},
                device_scale_factor=dpr, is_mobile=True, has_touch=True)
            page = await context.new_page()
            errors = []
            page.on('pageerror', lambda e: errors.append(str(e)))
            page.on('console', lambda m: errors.append(m.text) if m.type == 'error' else None)
            await page.goto('http://127.0.0.1:3000')
            await page.locator('#launch').wait_for(state='visible', timeout=60000)

            async def set_safe(values):
                await page.evaluate('''values => ['top','right','bottom','left'].forEach((side,i) =>
                    document.documentElement.style.setProperty('--safe-'+side, values[i]+'px'))''', values)
                await page.wait_for_timeout(180)

            async def assert_fit(values):
                # This failed before the fix: an 844px canvas started at x=47 and
                # ended at x=891, beyond both the 797px safe edge and the screen.
                await page.wait_for_function('''() => {
                    const c = document.querySelector('canvas'), r = c.getBoundingClientRect();
                    return Math.abs(c.width - r.width * devicePixelRatio) <= 1 &&
                        Math.abs(c.height - r.height * devicePixelRatio) <= 1;
                }''')
                data = await page.evaluate('''() => ({
                    canvas: document.querySelector('canvas').getBoundingClientRect().toJSON(),
                    game: document.querySelector('#game').getBoundingClientRect().toJSON(),
                    width: visualViewport.width, height: visualViewport.height,
                    scrollWidth: document.documentElement.scrollWidth, innerWidth
                })''')
                c, g = data['canvas'], data['game']
                for key in ('left', 'top', 'width', 'height'):
                    assert abs(c[key] - g[key]) < 1, (name, key, data)
                assert abs(c['left'] - values[3]) < 1, (name, data)
                assert abs(c['top'] - values[0]) < 1, (name, data)
                assert abs(c['right'] - (data['width'] - values[1])) < 1, (name, data)
                assert abs(c['bottom'] - (data['height'] - values[2])) < 1, (name, data)
                assert data['scrollWidth'] <= data['innerWidth'], (name, data)
                return c

            async def layout():
                r = await page.locator('canvas').bounding_box()
                scale = min(r['width'] / 960, r['height'] / 540)
                return r, scale, r['width'] / scale, r['height'] / scale

            async def tap(x, y):
                r, scale, _, _ = await layout()
                await page.touchscreen.tap(r['x'] + x * scale, r['y'] + y * scale)
                await page.wait_for_timeout(150)

            async def screen(value):
                await page.wait_for_function('(s) => document.querySelector("canvas").dataset.screen === s', arg=value)

            async def pause_and_resume():
                _, _, w, h = await layout()
                await tap(w - (93 if h > w else 51), 65 if h > w else 40)
                await screen('pause')
                await tap(w / 2, h / 2 + (-112 if h > w else -24))
                await screen('play')

            await set_safe(safe)
            await assert_fit(safe)
            await page.locator('#launch').click()
            _, _, w, h = await layout()
            portrait = h > w
            await tap(200, h * (0.63 if portrait else 0.64) + 30)
            await screen('map')
            await tap(190, h - (262 if portrait else 41))
            await screen('cutscene')
            await tap(w - (170 if portrait else 96), 122 if portrait else 33)
            await screen('play')
            await pause_and_resume()
            await page.screenshot(path=str(OUT / f'{name}-thumb-controls.png'), scale='css')
            if name == 'notched-landscape':
                cdp = await context.new_cdp_session(page)
                r, scale, w, h = await layout()
                def finger(index, x, y):
                    return {'id': index, 'x': r['x'] + x * scale, 'y': r['y'] + y * scale}
                points = [finger(1, 200, h - 88), finger(2, w - 218, h - 122)]
                await cdp.send('Input.dispatchTouchEvent', {'type': 'touchStart', 'touchPoints': points})
                await page.wait_for_timeout(400)
                points[1] = finger(2, w - 88, h - 88)
                await cdp.send('Input.dispatchTouchEvent', {'type': 'touchMove', 'touchPoints': points})
                await page.wait_for_timeout(160)
                await page.screenshot(path=str(OUT / 'notched-two-thumb-jump.png'), scale='css')
                # Rotate with both fingers held: resize must clear their ownership.
                await page.set_viewport_size({'width': 390, 'height': 844})
                safe = [59, 0, 34, 0]
                await set_safe(safe)
                await assert_fit(safe)
                await cdp.send('Input.dispatchTouchEvent', {'type': 'touchEnd', 'touchPoints': []})
                await pause_and_resume()
                await page.screenshot(path=str(OUT / 'notched-rotated-portrait.png'), scale='css')
                # Simulate the available height changing with browser bars.
                await page.set_viewport_size({'width': 390, 'height': 720})
                await assert_fit(safe)
                await pause_and_resume()
                # Opposite landscape orientation / asymmetric cutout.
                await page.set_viewport_size({'width': 844, 'height': 390})
                safe = [0, 59, 21, 44]
                await set_safe(safe)
                await assert_fit(safe)
                await pause_and_resume()
                await page.evaluate('''() => {
                    const request = document.documentElement.requestFullscreen.bind(document.documentElement);
                    document.documentElement.requestFullscreen = async () => {
                        try { return await request(); }
                        catch (error) { window.fullscreenError = String(error); throw error; }
                    };
                }''')
                await page.locator('#fullscreen').tap()
                await page.wait_for_function('!!document.fullscreenElement || window.fullscreenError')
                fullscreen_error = await page.evaluate('window.fullscreenError || null')
                assert not fullscreen_error, fullscreen_error
                await assert_fit(safe)
                await page.evaluate('document.exitFullscreen()')
                await assert_fit(safe)
                await pause_and_resume()
            assert not errors, (name, errors)
            results.append({'viewport': name, 'dpr': dpr, 'errors': errors})
            print(name, 'passed', flush=True)
            await context.close()
        await browser.close()
        (OUT / 'mobile-layout-results.json').write_text(json.dumps(results, indent=2))
        print(json.dumps(results, indent=2))

asyncio.run(run())
