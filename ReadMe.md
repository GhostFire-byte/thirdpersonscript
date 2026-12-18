\# ollieE — stealth third person for Roblox



Force third person in first-person horror games. Unlock the mouse. Optional true-shiftlock. Stealth layer via metatable hooks. GUI panel + log tab.



Built for \*\*The Mimic\*\* but generic — works on any game that forces first person.



\---



\## Install


repo/

&#x09;main/

&#x09;	loader.lua ← entry point

&#x09;	compat.lua ← forced pre-load compatibility check

&#x09;	ClickGUI.lua ← UI library

&#x09;	stealth\_core.lua ← core logic (v12)

&#x09;	loader\_gui.lua ← panel builder





Edit `loader.lua` line 1 to point at your repo:



```lua

local BASE = "https://raw.githubusercontent.com/YOURNAME/YOURREPO/main/"



loadstring(game:HttpGet("https://raw.githubusercontent.com/YOURNAME/YOURREPO/main/loader.lua"))()



On first run, check the Log tab. The line \[FLAG #1] trap\_installed via=hookmetamethod+nc spoof=true tells you the stealth layer installed cleanly and newcclosure wrapped the hooks.



Panel

Toggle window with K. Drag the top bar to move it.



Main tab



Enable Third Person — force Classic camera, unlock mouse, install trap



Restore Original State — soft stop, back to vanilla Roblox



Force Terminate — hard kill (must re-run loader to use again)



Force Show Cursor — toggle a glowing white dot fallback at mouse position



Advanced tab



True Shiftlock (default on) — character turns with camera while shiftlocked



Use RenderStepped (default off) — enforce every frame instead of every 0.25s. Flip on if game fights the camera hard.



Spoof Reads (default on) — game sees fake values (LockFirstPerson, zoom 0.5, mouse LockCenter)



Verbose (default off) — also print flags to console (F9). Off = GUI log only.



Swallow MouseIcon (default on) — eat the game's MouseIconEnabled = false writes so cursor stays visible



Mouse Spoof Mode (default static) — static always reports LockCenter (blocks re-locks). dynamic reports real value (matches reality but lets game re-lock).



Spoof Zoom (default on) — report 0.5 when game reads zoom



Release Zoom On Unlock (default on) — drop zoom clamp when third person is off



Reset Camera Subject — force CameraSubject = Humanoid



Reinstall Trap — teardown + reinstall the metatable trap



Log tab — live flags, capped at 200 entries. hostile\_write = game tried to re-lock you. trap\_installed = stealth layer active. trap\_unavailable = executor lacks hooks.



Keybinds

Key	Action

K	Toggle panel

LeftCtrl	Toggle shiftlock

No other keybinds wired — panel is mouse-clickable. Add your own via ClickGUI:AddKeybind() later if needed.



What it actually does

Third person — sets Player.CameraMode = Classic, CameraMinZoomDistance = 12, Camera.CameraType = Custom. Game's first-person lock is undone.



Mouse unlock — MouseBehavior = Default, MouseIconEnabled = true, GuiService.AutoSelectGuiEnabled = false.



Stealth layer — hooks \_\_index / \_\_newindex on the game metatable. Game scripts reading CameraMode get LockFirstPerson back (thinks it's still locked). Game writing CameraMode = LockFirstPerson gets swallowed. Flags every hostile write.



Shiftlock (LeftCtrl) — locks mouse center, applies shoulder offset, optionally drives HumanoidRootPart.CFrame to face camera every frame (true-shiftlock).



Cursor dot fallback — glowing white dot with pulsing outer glow, spawns at mouse position. Used when the game hides its own cursor in forced third person.



Known limitations

Serverside: camera/mouse props never replicate. Server has no idea you're in third person. Shiftlock is client-only — other players see your character facing its movement direction (vanilla AutoRotate), never your camera angle.



Custom camera modules: games that drive Camera.CFrame or CameraType = Scriptable per-frame can out-fight the trap. Toggle Use RenderStepped on if it jitters.



hookmetamethod can't be unwound: repeated enable/disable cycles stack inert hook layers. Re-run loader for a fresh install.



newcclosure: only defeats iscclosure checks. Behavioral detection (CameraMode read after hostile write doesn't change) still works.



Static mouse spoof: always reports LockCenter. Games that read MouseBehavior expecting Default when unlocked see the mismatch — flip to dynamic if it causes GUI input bugs.



Troubleshooting

trap\_unavailable in Log tab — Madium lacks hookmetamethod / getrawmetatable. Property overrides still work; read-spoof is dead. Detection risk on strict anti-cheats.



trap\_installed via=hookmetamethod (no +nc) — Madium rejected the C-wrapped hook. Fallback to plain Lua closures ran. Hooks work; iscclosure can detect them.



Cursor invisible in third person — hit Force Show Cursor. Sets MouseIconEnabled = true + spawns the glowing dot.



Camera snaps back to first person constantly — toggle Use RenderStepped on. Still fights? Game uses a custom camera module — the trap needs a CameraModule.Update hook (not in v12).



No mouse unlock — check Swallow MouseIcon is on. If game spams MouseBehavior = LockCenter per frame, flip Mouse Spoof Mode to dynamic.



Everything died after Force Terminate — that's by design. Re-run loader to resurrect.



Version

v12 — newcclosure-wrapped hooks, compat check, cursor dot, log tab.



Check at runtime: \_G.\_ollieE\_stealth.status().version

