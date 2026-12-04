"""Exercise the exported game in desktop and mobile Chromium; no game test hooks."""
import asyncio
import json
from pathlib import Path
from playwright.async_api import async_playwright

OUT = Path(__file__).resolve().parents[1] / "build" / "checks"
OUT.mkdir(parents=True, exist_ok=True)


async def run():
    async with async_playwright() as p:
        browser = await p.chromium.launch(
            executable_path="/usr/bin/chromium", headless=True,
            args=["--no-sandbox", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"],
        )
        results = []
        for name, width, height, mobile in [("desktop", 1280, 720, False), ("phone-landscape", 844, 390, True), ("phone-portrait", 390, 844, True)]:
            context = await browser.new_context(viewport={"width": width, "height": height}, is_mobile=mobile, has_touch=mobile, device_scale_factor=1)
            page = await context.new_page()
            errors = []
            page.on("pageerror", lambda error: errors.append(str(error)))
            page.on("console", lambda msg: errors.append(msg.text) if msg.type == "error" else None)
            await page.goto("http://127.0.0.1:3000", wait_until="networkidle")
            await page.locator("#launch").wait_for(state="visible", timeout=60000)
            assert await page.locator("#splash").get_attribute("src") == "studio-splash.png"
            assert await page.locator("#splash").evaluate("image => image.complete && image.naturalWidth === 720")
            await page.screenshot(path=str(OUT / f"{name}-studio-splash.png"))
            await page.locator("#launch").click()
            await page.wait_for_timeout(500)
            await page.screenshot(path=str(OUT / f"{name}-title.png"))
            scale = min(width / 960, height / 540)
            logical_w, logical_h = width / scale, height / scale

            async def tap(x, y):
                if mobile:
                    await page.touchscreen.tap(x * scale, y * scale)
                else:
                    await page.mouse.click(x * scale, y * scale)
                await page.wait_for_timeout(180)

            await tap(200, logical_h * (0.63 if height > width else 0.64) + 30)
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'map'")
            await page.screenshot(path=str(OUT / f"{name}-districts.png"))
            await tap(190, logical_h - (262 if height > width else 41))
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'cutscene'")
            await page.wait_for_timeout(600)
            await page.screenshot(path=str(OUT / f"{name}-cutscene.png"))
            for _ in range(8):
                await page.keyboard.press("Enter")
            await page.wait_for_timeout(300)
            await page.screenshot(path=str(OUT / f"{name}-nib-cutscene.png"))
            await tap(logical_w - (170 if height > width else 96), 122 if height > width else 33)
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'play'")
            await page.wait_for_timeout(350)
            await page.screenshot(path=str(OUT / f"{name}-game.png"))
            if not mobile:
                await page.keyboard.down("w")
                await page.wait_for_timeout(180)
                await page.screenshot(path=str(OUT / "desktop-w-jump.png"))
                await page.keyboard.up("w")
                await page.wait_for_timeout(450)
                await page.keyboard.down("ControlLeft")
                await page.wait_for_timeout(800)
                await page.screenshot(path=str(OUT / "desktop-charge-right.png"))
                await page.keyboard.down("a")
                await page.wait_for_timeout(80)
                await page.keyboard.up("a")
                await page.screenshot(path=str(OUT / "desktop-charge-left.png"))
                await page.keyboard.up("ControlLeft")
            # Simultaneous independent fingers: run, jump, charge, then release.
            if mobile:
                cdp = await context.new_cdp_session(page)
                points = [{"x": 202 * scale, "y": (logical_h - 79) * scale, "id": 1},
                          {"x": (logical_w - 62) * scale, "y": (logical_h - 147) * scale, "id": 2},
                          {"x": (logical_w - 186) * scale, "y": (logical_h - 84) * scale, "id": 3}]
                if height > width:
                    points = [{"x": 270 * scale, "y": (logical_h - 140) * scale, "id": 1},
                              {"x": (logical_w - 110) * scale, "y": (logical_h - 160) * scale, "id": 2},
                              {"x": (logical_w - 310) * scale, "y": (logical_h - 260) * scale, "id": 3}]
                await cdp.send("Input.dispatchTouchEvent", {"type": "touchStart", "touchPoints": points})
                await page.wait_for_timeout(720)
                await page.screenshot(path=str(OUT / f"{name}-charging.png"))
                await cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
            else:
                await page.keyboard.down("d")
                await page.keyboard.down("Space")
                await page.keyboard.down("ControlLeft")
                await page.wait_for_timeout(720)
                await page.keyboard.up("Space")
                await page.keyboard.up("ControlLeft")
                await page.keyboard.up("d")
            await page.wait_for_timeout(250)
            await page.screenshot(path=str(OUT / f"{name}-combat.png"))
            await tap(logical_w - (93 if height > width else 51), 65 if height > width else 40)
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'pause'")
            await page.screenshot(path=str(OUT / f"{name}-pause.png"))
            if mobile:
                await tap(logical_w / 2, logical_h / 2 + (30 if height > width else 39))
            else:
                await page.keyboard.press("Tab")
                await page.keyboard.press("Enter")
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'controls'")
            await page.screenshot(path=str(OUT / f"{name}-keyboard-controls.png"))
            if not mobile:
                await page.keyboard.press("Escape")
                await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'pause'")
                await page.keyboard.press("Tab")
                await page.keyboard.press("Enter")
                await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'controls'")
            await tap(logical_w - (134 if height > width else 94), 77 if height > width else 60)
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'pause'")
            # Restore through the same dot matrix a player uses, then reload storage.
            await tap(logical_w / 2, logical_h / 2 + (310 if height > width else 159))
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'map'")
            await tap(logical_w - (134 if height > width else 94), 77 if height > width else 60)
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'title'")
            await tap(200, logical_h * (0.63 if height > width else 0.64) + (205 if height > width else 100))
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'password'")
            payload, crc = 0xA1, 0xA1
            for _ in range(8):
                crc = ((crc << 1) ^ (7 if crc & 128 else 0)) & 255
            matrix = payload | crc << 8
            if not mobile:
                await tap(560, 197)
                await page.keyboard.type(f"AGZ-{matrix:04X}")
                await page.keyboard.press("Enter")
            else:
                origin_x, origin_y, cell, half = (logical_w / 2 - 246, 295, 130, 56) if height > width else (120, 209, 60, 24)
                for bit in range(16):
                    if matrix & (1 << bit):
                        await tap(origin_x + (bit % 4) * cell + half, origin_y + (bit // 4) * cell + half)
            await page.screenshot(path=str(OUT / f"{name}-password.png"))
            await tap(480 if height > width else 560, logical_h - (253 if height > width else 56))
            await page.wait_for_function("document.querySelector('canvas').dataset.screen === 'map' && document.querySelector('canvas').dataset.progress === '[0]'")
            await page.reload(wait_until="networkidle")
            await page.locator("#launch").wait_for(state="visible", timeout=60000)
            await page.locator("#launch").click()
            await page.wait_for_function("document.querySelector('canvas').dataset.progress === '[0]'")
            results.append({"viewport": name, "errors": errors})
            assert not errors, (name, errors)
            await context.close()
        await browser.close()
        (OUT / "browser-results.json").write_text(json.dumps(results, indent=2))
        print(json.dumps(results, indent=2))


asyncio.run(run())
