-- Bootstrap: saved settings, no build warning, /gpearls and the options page.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

-- A development copy on a build the tests never saw: the whole login sequence
-- (ADDON_LOADED, PLAYER_LOGIN, the first PLAYER_ENTERING_WORLD) says nothing
-- about the build (#148: no addon records or announces the build it was checked on).
GetBuildInfo = function() return "1.60.1", "99999", "Oct 20 2026", 16001 end

-- Missing SavedVariables still load.
GlassPearlsDB = nil
local GP = loadAddon({ pearls = false })   -- the framework alone: "no pearls yet"
local loginChat = newChat()
local aboutBuild = 0
for _, l in ipairs(loginChat) do
    if l:find("99999", 1, true) or l:lower():find("build", 1, true) then aboutBuild = aboutBuild + 1 end
end
eq(GP.IsDev(), true, "the tests' copy is a development copy")
eq(aboutBuild, 0, "a dev copy on another build says nothing about the build at login")
eq(type(GlassPearlsDB), "table", "missing saved variables become a table")
eq(GP.db, GlassPearlsDB, "the addon keeps the saved table")
eq(type(GlassPearlsDB.pearls), "table", "  with a pearls table")
eq(type(GlassPearlsCharDB), "table", "missing per-character saved variables become a table")
eq(type(GlassPearlsSyncDB), "table", "the sync store becomes a table")
check(next(GP.failures) == nil, "nothing failed to load")
eq(#GP.eventFailures, 0, "every event registered")

-- The Esc > Options > AddOns page: registered once at login, and blank-proof
-- (hidden at creation, built on its first OnShow), with a button to the window.
eq(#WoW.categories, 1, "one options category")
check(WoW.categories[1].registered, "it is an AddOns category")
local panel = GP.Options._test.panel
check(not panel:IsShown(), "the page is hidden at creation")
panel:Show()
check(panel.built and panel.open, "the page builds on its first show, with an Open button")
check(not GP.Options.IsOpen(), "the window isn't open yet")
panel.open:GetScript("OnClick")(panel.open)
check(GP.Options.IsOpen(), "its button opens the window")
GP.Options._test.win():Hide()

-- /gpearls
newChat()
SlashCmdList.GLASSPEARLS("")
check(GP.Options.IsOpen(), "/gpearls opens the window")
eq(#newChat(), 0, "  and prints nothing")
SlashCmdList.GLASSPEARLS("")
check(not GP.Options.IsOpen(), "/gpearls again closes it")
SlashCmdList.GLASSPEARLS("help")
eq(#newChat(), #GP.HelpLines(), "/gpearls help prints the help list")
SlashCmdList.GLASSPEARLS("list")
local lines = newChat()
check(lines[1] and lines[1]:find("no pearls yet", 1, true), "/gpearls list without pearls")
SlashCmdList.GLASSPEARLS("failures")
lines = newChat()
check(lines[1] and lines[1]:find("no failures"), "/gpearls failures reports none")
SlashCmdList.GLASSPEARLS("version")
lines = newChat()
check(lines[1] and lines[1]:find("client 1.60.1.99999", 1, true), "/gpearls version names the client build")
check(lines[1] and not lines[1]:find("measured", 1, true), "  and no build it was measured on")
check(lines[1] and lines[1]:find("version dev", 1, true), "a deployed copy reports dev")
check(lines[1] and lines[1]:find("look forever", 1, true), "  and the look in use")
SlashCmdList.GLASSPEARLS("options")
check(GP.Options.IsOpen(), "/gpearls options opens the window")
GP.Options._test.win():Hide()
SlashCmdList.GLASSPEARLS("sync")
lines = newChat()
check(lines[1] and lines[1]:find("LibAccountSync-1.0", 1, true), "/gpearls sync prints the library's readout")

-- A failure recorded anywhere shows up in /gpearls failures.
GP.API.Fail("demo", "boom")
newChat()
SlashCmdList.GLASSPEARLS("failures")
lines = newChat()
check(lines[1] and lines[1]:find("demo: boom", 1, true), "/gpearls failures lists recorded failures")
GP.failures.demo = nil

WoW.addonVersion = "1.2.0"
eq(GP.VersionText(), "1.2.0", "a release shows its version")
WoW.addonVersion = "dev"

done("test_boot")
