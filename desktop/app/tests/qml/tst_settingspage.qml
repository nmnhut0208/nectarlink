// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import app.nectarlink

// Settings as it is before its sections move to their own files: it loads
// with the stubs, every section is built with its title, the sidebar and
// One page show those titles, search finds a row in every section, and
// links reach their rows through findRow and openTarget.
Item {
    id: root
    width: 1100
    height: 800

    Component {
        id: pageComponent
        SettingsPage {
            width: root.width
            height: root.height
            active: true
        }
    }

    TestCase {
        name: "SettingsPage"
        when: windowShown

        // The sections in the order links, the sidebar and One page use.
        readonly property var sectionIds: [
            "devices", "permissions", "install_phone",
            "calls", "messages", "notifications", "photos", "files", "clipboard", "screen",
            "camera", "sound", "control", "lock_wake",
            "appearance", "general", "shortcuts", "agents", "storage", "connection", "updates", "help"
        ]

        function addPhone() {
            DeviceList.append({
                deviceId: "phone-1", name: "Pixel 9", rawName: "Pixel 9", hasNickname: false,
                kind: "phone", os: "android", osVersion: "15", model: "Pixel 9", online: true,
                path: "lan", rttMs: 12, battery: 80, charging: false, batteryPlugged: "",
                batteryFullIn: -1, cellBars: -1, cellType: "", wifiBars: 3, power: "assist",
                lastSeen: 0, pairedAt: 0, accent: "", screen: "", reconnect: true,
                proximity: "", proximityReason: "", notifyHeldAway: false, awayNotify: true,
                awayControl: true, proximityLevel: "room", proximityRssi: -999
            })
            DeviceList.revision += 1
        }

        function make() {
            const page = createTemporaryObject(pageComponent, root)
            verify(page, "SettingsPage loads with the stubs")
            return page
        }

        function rowsOf(page, id) {
            const rows = []
            page.collectRows(page.sectionItem(id), id, rows)
            return rows
        }

        function shownTexts(item, into) {
            if (!item || !item.visible)
                return into
            if (typeof item.text === "string" && item.text.length > 0)
                into.push(item.text)
            const kids = item.children
            for (let i = 0; i < kids.length; i++)
                shownTexts(kids[i], into)
            return into
        }

        function init() {
            DeviceList.clear()
            DeviceList.revision += 1
            Preferences.settingsLayout = "sidebar"
            Preferences.newSettings = "[]"
            AppController.featureStates = ({})
            AppController.capsRevision += 1
        }

        function cleanup() {
            DeviceList.clear()
            DeviceList.revision += 1
            Preferences.settingsLayout = "sidebar"
        }

        function test_loads_without_script_errors() {
            failOnWarning(/ReferenceError/)
            failOnWarning(/TypeError/)
            failOnWarning(/Required property/)
            failOnWarning(/Unable to assign \[undefined\]/)
            addPhone()
            const page = make()
            wait(200)
            compare(page.currentSection, "devices")
        }

        function test_every_section_is_built_with_its_title() {
            const page = make()
            compare(page.categories.map((c) => c.id), sectionIds)
            compare(page.groups.map((g) => g.id), ["devices", "features", "app"])
            for (let i = 0; i < page.categories.length; i++) {
                const c = page.categories[i]
                const section = page.sectionItem(c.id)
                verify(section !== null, c.id + " has a section")
                compare(section.title, c.title, c.id)
                compare(section.subtitle, c.subtitle, c.id)
                compare(page.sectionTitle(c.id), c.title, c.id)
            }
            compare(page.groupLabelFor("devices"), page.groupTitle("devices"))
            compare(page.groupLabelFor("calls"), page.groupTitle("features"))
            compare(page.groupLabelFor("appearance"), page.groupTitle("app"))
            compare(page.groupLabelFor("permissions"), "")
        }

        function test_the_sidebar_shows_every_section_and_group_title() {
            const page = make()
            verify(!page.onePage)
            const texts = shownTexts(page, [])
            for (let i = 0; i < page.groups.length; i++)
                verify(texts.indexOf(page.groups[i].title) >= 0, page.groups[i].title)
            for (let i = 0; i < page.categories.length; i++)
                verify(texts.indexOf(page.categories[i].title) >= 0, page.categories[i].title)
        }

        function test_the_sidebar_shows_one_section_at_a_time() {
            const page = make()
            verify(page.sectionItem("devices").visible)
            page.showSection("camera")
            compare(page.currentSection, "camera")
            tryVerify(() => page.sectionItem("camera").visible)
            tryVerify(() => !page.sectionItem("devices").visible)
            page.showSection("no_such_section")
            compare(page.currentSection, "camera", "an unknown section changes nothing")
        }

        function test_one_page_shows_every_section_header() {
            Preferences.settingsLayout = "one_page"
            const page = make()
            verify(page.onePage)
            for (let i = 0; i < page.categories.length; i++) {
                const c = page.categories[i]
                const section = page.sectionItem(c.id)
                verify(section.visible, c.id + " shows on one page")
                verify(section.header.visible, c.id + " has its header")
                compare(section.header.title, c.title, c.id)
            }
        }

        function test_search_finds_a_row_in_every_section() {
            addPhone()
            const page = make()
            // Device cards (Permissions, each feature's switches) follow the device list.
            tryVerify(() => rowsOf(page, "permissions").length > 0)
            for (let i = 0; i < sectionIds.length; i++) {
                const id = sectionIds[i]
                const rows = rowsOf(page, id)
                if (id === "install_phone") {
                    // Its steps aren't rows; the section itself is found by name.
                    compare(rows.length, 0)
                    verify(page.findSettings(page.sectionTitle(id)).some((r) => r.section === id),
                           "the Install on a phone section is found by its name")
                    continue
                }
                verify(rows.length > 0, id + " has searchable rows")
                let found = false
                for (let r = 0; r < rows.length && !found; r++)
                    found = page.findSettings(rows[r].title).some((hit) => hit.section === id && hit.item === rows[r].item)
                verify(found, "search finds a row in " + id)
            }
        }

        function test_typing_a_search_lists_results() {
            const page = make()
            page.searchQuery = "nectar island"
            verify(page.searchResults.some((r) => r.section === "general" && r.title === "Nectar Island"))
            page.searchQuery = "quit"
            verify(page.searchResults.some((r) => r.section === "general" && r.title === "Quit NectarLink"))
            // Install on a phone has no rows, so its name finds the section itself.
            page.searchQuery = page.sectionTitle("install_phone")
            verify(page.searchResults.some((r) => r.section === "install_phone" && r.item === null),
                   "a section is found by its name")
            page.searchQuery = ""
            compare(page.searchResults.length, 0)
        }

        function test_findRow_finds_rows_by_key_object_name_and_title() {
            addPhone()
            const page = make()
            const cases = [
                // By the title links name.
                ["general", "island", "Nectar Island"],
                ["sound", "speaker", "Stream PC audio to phone"],
                ["camera", "webcam", "Virtual camera add-on"],
                ["files", "folder_sync", "Synced folders"],
                ["files", "recordings", "Voice recordings"],
                ["lock_wake", "wol", "Wake from your phone"],
                ["help", "report", "Report a problem"],
                ["shortcuts", "palette", "Command palette"],
                ["shortcuts", "shelf", "File shelf"],
                ["clipboard", "passwords", "Sync copied passwords"],
                ["clipboard", "sync-clipboard", "Sync clipboard"],
                ["notifications", "battery", "Battery alerts"],
                ["photos", "photo-backup", "Photo backup"],
                ["calls", "calls", "Microphone for calls"],
                // By its New key.
                ["devices", "own-name", "This PC's name"],
                ["files", "received-folder", "Save received files in"],
                ["screen", "frame-rate", "Frame rate"],
                // By its object name.
                ["files", "receivedFolderRow", "Save received files in"],
                ["general", "on-close", "When closing the window"]
            ]
            for (let i = 0; i < cases.length; i++) {
                const row = page.findRow(cases[i][0], cases[i][1])
                verify(row !== null, cases[i][0] + ":" + cases[i][1])
                compare(row.title, cases[i][2], cases[i][0] + ":" + cases[i][1])
            }
            compare(page.findRow("general", "no-such-row"), null)
            compare(page.findRow("help", "island"), null, "a row is looked for in its own section")
        }

        // The innermost visible item at `item`'s middle, for a failure message.
        function deepestAt(from, item) {
            let at = item.mapToItem(from, item.width / 2, item.height / 2)
            let found = from
            for (;;) {
                const next = found.childAt(at.x, at.y)
                if (!next)
                    break
                at = found.mapToItem(next, at.x, at.y)
                found = next
            }
            return String(found) + " " + (found.objectName || "")
        }

        // Scrolls `item` into view in its section and waits for it.
        function reveal(page, section, item) {
            page.showSection(section, item)
            tryVerify(() => {
                const at = item.mapToItem(root, 0, 0)
                return item.visible && at.y >= 0 && at.y + item.height <= root.height
            }, 2000, "on screen")
        }

        function test_an_island_trigger_chip_flips_once_wherever_it_is_clicked() {
            Preferences.nectarIsland = true
            Preferences.nectarIslandCalls = true
            const page = make()
            const chip = findChild(page, "triggerChip:calls")
            const inner = findChild(page, "triggerSwitch:calls")
            verify(chip && inner)
            reveal(page, "general", chip)
            verify(!inner.interactive, "the switch in it only shows it")
            verify(!inner.activeFocusOnTab)
            // On the switch itself: one flip, not two.
            mouseClick(inner)
            compare(Preferences.nectarIslandCalls, false, "under the click: " + deepestAt(page, inner))
            verify(!inner.shownOn)
            // On the chip's words.
            mouseClick(chip, 12, chip.height / 2)
            compare(Preferences.nectarIslandCalls, true)
            // From the keyboard, on the chip.
            chip.forceActiveFocus(Qt.TabFocusReason)
            keyClick(Qt.Key_Space)
            compare(Preferences.nectarIslandCalls, false)
            compare(chip.Accessible.checked, false)
            Preferences.nectarIslandCalls = true
        }

        function test_turning_a_folder_sync_rule_on_keeps_its_row() {
            Preferences.folderSyncRulesJson = JSON.stringify([
                { id: "sync-1", phoneFolder: "DCIM", pcFolder: "C:/Photos", mode: "one_way_phone_to_pc", enabled: false },
                { id: "sync-2", phoneFolder: "Music", pcFolder: "C:/Music", mode: "two_way", enabled: true }
            ])
            const page = make()
            const first = findChild(page, "syncRuleToggle:sync-1")
            const second = findChild(page, "syncRuleToggle:sync-2")
            verify(first && second)
            verify(!first.checked)
            Preferences.setFolderSyncRuleEnabled("sync-1", true)
            compare(findChild(page, "syncRuleToggle:sync-1"), first, "the same switch, not a new one")
            compare(findChild(page, "syncRuleToggle:sync-2"), second, "and its neighbour")
            verify(first.checked)
            Preferences.folderSyncRulesJson = "[]"
        }

        function test_turning_an_automation_rule_off_keeps_its_row() {
            Preferences.automationRulesJson = JSON.stringify([
                { id: "auto-1", trigger: "call_ringing", actionKind: "pause_pc_media", actionArg: "", enabled: true }
            ])
            const page = make()
            const rule = findChild(page, "automationRuleToggle:auto-1")
            verify(rule)
            Preferences.setAutomationRuleEnabled("auto-1", false)
            compare(findChild(page, "automationRuleToggle:auto-1"), rule)
            verify(!rule.checked)
            Preferences.automationRulesJson = "[]"
        }

        function test_links_open_their_section_and_row() {
            const page = make()
            page.openTarget("settings:general:island")
            compare(page.currentSection, "general")
            compare(page.pendingRow, page.findRow("general", "island"))
            // Links from before #813 open where those settings live now.
            page.openTarget("settings:support")
            compare(page.currentSection, "help")
            page.openTarget("settings:files_sync:folder_sync")
            compare(page.currentSection, "files")
            compare(page.pendingRow, page.findRow("files", "folder_sync"))
            page.openTarget("settings:camera_audio")
            compare(page.currentSection, "camera")
            // Not a settings link.
            page.openTarget("home:device")
            compare(page.currentSection, "camera")
        }
    }
}
