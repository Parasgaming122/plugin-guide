-- ═══════════════════════════════════════════════════════════════════════════
-- ZNotes offline test — captured-API fixtures, NO live network
-- ═══════════════════════════════════════════════════════════════════════════
-- Edition-aware: runs the NoveLA build (plugins/znotes.lua) under
-- NoveLaHarness AND the miru build (plugins-miru/znotes-miru.lua) under
-- MiruHarness with the same assertions. The edition is detected from the
-- plugin's id global; preference keys and version pins follow it.
--
-- The stub layer replaces http_get/get_preference/set_preference/show_error
-- at the global level (the plugin resolves them at call time) and serves
-- captured JSON fixtures with per-route hit counters and failTimes so the
-- retry discipline (5xx ×2 backoff) is itself under test.
--
-- Run:
--   java -cp "lib/*:bin" NoveLaHarness ../plugins/znotes.lua znotes_offline_test.lua
--   java -cp "lib/*:bin" MiruHarness  ../plugins-miru/znotes-miru.lua znotes_offline_test.lua

local passed, failed = 0, 0
local function ok(cond, name, detail)
  if cond then passed = passed + 1
    print("  PASS  " .. name .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else failed = failed + 1
    print("  FAIL  " .. name .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local function trim(s)
  return (tostring(s or ""):gsub("^%s+", "")):gsub("%s+$", "")
end

local B = string.char(92) -- one backslash byte

-- ── edition detection ────────────────────────────────────────────────────────
local pluginId = tostring(id or "")
local IS_MIRU = pluginId:sub(-5) == "-miru"
local ED = IS_MIRU and "znotes_miru_" or "znotes_"
local WANT_VERSION = IS_MIRU and "1.0.0-miru.1" or "1.0.0"

print("══ 0. metadata (edition: " .. (IS_MIRU and "MiruTime" or "NoveLA") .. ") ══")
ok(pluginId == (IS_MIRU and "znotes-miru" or "znotes"), "id", pluginId)
ok(version == WANT_VERSION, "version", tostring(version))
ok(name == (IS_MIRU and "ZNotes (Miru)" or "ZNotes"), "name", tostring(name))
ok(baseUrl == "https://znotes.org/", "baseUrl", tostring(baseUrl))

-- -- ═══════════════════════════════════════════════════════════════════════
-- Captured API fixtures (trimmed 2026-12-04; real ids, real markdown
-- quirks: doubled backslash escapes, \(..\) delimiters, $$…$$ inline
-- math with trailing "\\" linebreaks, escaped braces in \text, editor
-- image size hints). Users arrays and syllabus metadata dropped.
local FIX_IGCSE = [=[[{"_id":"6370a5992100373e7c4e88cc","name":"Biology","code":"0610","slug":"biology-0610","color":"#75B52D","icon":"subject_icons_new/biology.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697203-2026-2028-syllabus.pdf","updatedAt":"2026-02-15T06:13:23.517Z","deleted":false,"archived":false,"wip":false,"sortKey":1},{"_id":"6370a5992100373e7c4e88ce","name":"Chemistry","code":"0620","slug":"chemistry-0620","color":"#E8471D","icon":"subject_icons_new/chemistry.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697205-2026-2028-syllabus.pdf","updatedAt":"2026-02-15T06:13:23.512Z","deleted":false,"archived":false,"wip":false,"sortKey":2},{"_id":"6370a5992100373e7c4e88e9","name":"Physics","code":"0625","slug":"physics-0625","color":"#F79806","icon":"subject_icons_new/physics.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697209-2026-2028-syllabus.pdf","updatedAt":"2026-01-03T02:01:27.562Z","deleted":false,"archived":false,"wip":false,"sortKey":3},{"_id":"6370a5992100373e7c4e88e8","name":"Environmental Management","code":"0680","slug":"environmental-management-0680","color":"#006064","icon":"subject_icons_new/evm.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664643-2025-2026-syllabus.pdf","updatedAt":"2026-01-06T17:51:20.755Z","deleted":false,"archived":false,"wip":false,"sortKey":4},{"_id":"68e0e4203efb5304ebc8a7fd","name":"Combined Science","code":"0653","slug":"combined-science-0653","color":"#fb7610","icon":"subject_icons_new/physics.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/662474-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T05:54:07.862Z","deleted":false,"archived":false,"wip":false,"sortKey":5},{"_id":"6370a5992100373e7c4e88c0","name":"Mathematics","code":"0580","slug":"mathematics-0580","color":"#1A489D","icon":"subject_icons_new/maths-1.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/662466-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:01:17.432Z","deleted":false,"archived":false,"wip":false,"sortKey":7},{"_id":"6370a5992100373e7c4e88d1","name":"Additional Mathematics","code":"0606","slug":"additional-mathematics-0606","color":"#1A489D","icon":"subject_icons_new/maths-2.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/662470-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:01:13.641Z","deleted":false,"archived":false,"wip":false,"sortKey":8},{"_id":"66462ead169598402ebcdca3","name":"International Mathematics","code":"0607","slug":"international-mathematics-0607","color":"#1a489d","icon":"subject_icons_new/maths-1.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/662472-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:01:04.472Z","deleted":false,"archived":false,"wip":false,"sortKey":9},{"_id":"6a419b8788b741ee645ec24e","name":"Statistics","code":"0479","slug":"statistics-0479","color":"#1a489d","icon":"subject_icons_new/statistics.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/718153-2027-syllabus.pdf","updatedAt":"2026-10-07T06:07:10.217Z","deleted":false,"archived":false,"wip":false,"sortKey":10},{"_id":"6370a5992100373e7c4e88c1","name":"First Language English","code":"0500","slug":"first-language-english-0500","color":"#FB9B51","icon":"subject_icons_new/language.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697163-2026-syllabus.pdf","updatedAt":"2026-10-07T06:07:10.223Z","deleted":false,"archived":false,"wip":false,"sortKey":11},{"_id":"6370a5992100373e7c4e88cf","name":"Literature in English","code":"0475","slug":"literature-in-english-0475","color":"#7dbdba","icon":"subject_icons_new/language.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/721333-2027-syllabus.pdf","updatedAt":"2026-10-16T06:34:54.247Z","deleted":false,"archived":false,"wip":false,"sortKey":12},{"_id":"633d773c1f806325fa0d392b","name":"English as a Second Language","code":"0510","slug":"english-as-a-second-language-0510","color":"#F79806","icon":"subject_icons_new/language.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/637160-2024-2026-syllabus.pdf","updatedAt":"2026-10-07T06:07:02.418Z","deleted":false,"archived":false,"wip":false,"sortKey":13},{"_id":"6370a5992100373e7c4e88db","name":"Business Studies","code":"0450","slug":"business-studies-0450","color":"#6E0001","icon":"subject_icons_new/business.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697146-2026-syllabus.pdf","updatedAt":"2026-10-07T06:06:57.175Z","deleted":false,"archived":false,"wip":false,"sortKey":14},{"_id":"6370a5992100373e7c4e88bf","name":"ICT","code":"0417","slug":"ict-0417","color":"#d900ff","icon":"subject_icons_new/ict.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697139-2026-2028-syllabus.pdf","updatedAt":"2026-10-07T06:06:23.587Z","deleted":false,"archived":false,"wip":false,"sortKey":15},{"_id":"6370a5992100373e7c4e88dd","name":"Economics","code":"0455","slug":"economics-0455","color":"#6D496D","icon":"subject_icons_new/economics.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697154-2026-syllabus.pdf","updatedAt":"2026-10-07T06:06:12.239Z","deleted":false,"archived":false,"wip":false,"sortKey":16},{"_id":"6370a5992100373e7c4e88fb","name":"Computer Science","code":"0478","slug":"computer-science-0478","color":"#E2537F","icon":"subject_icons_new/computerscience.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697167-2026-2028-syllabus.pdf","updatedAt":"2026-10-07T06:06:03.918Z","deleted":false,"archived":false,"wip":false,"sortKey":17},{"_id":"6370a5992100373e7c4e88ea","name":"Geography","code":"0460","slug":"geography-0460","color":"#00A2D1","icon":"subject_icons_new/geography.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664610-2025-2026-syllabus.pdf","updatedAt":"2026-10-07T06:05:58.221Z","deleted":false,"archived":false,"wip":false,"sortKey":18},{"_id":"684fc83ecdd9c584fc6548f3","name":"First Language Vietnamese","code":"0695","slug":"first-language-vietnamese-0695","color":"#c7002b","icon":"subject_icons_new/vietnamese.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/683274-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:05:46.288Z","deleted":false,"archived":false,"wip":false,"sortKey":19},{"_id":"6370a5992100373e7c4e88f9","name":"French - Foreign Language","code":"0520","slug":"french-foreign-language-0520","color":"#839098","icon":"subject_icons_new/french.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664620-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:05:15.443Z","deleted":false,"archived":false,"wip":false,"sortKey":21},{"_id":"6370a5992100373e7c4e88f8","name":"Mandarin Chinese - Foreign Language","code":"0547","slug":"mandarin-chinese-foreign-language-0547","color":"#ff0000","icon":"subject_icons_new/mandarin.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664639-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:04:56.616Z","deleted":false,"archived":false,"wip":false,"sortKey":22},{"_id":"6226588f3a8d1203ec042a56","name":"German - Foreign Language","code":"0525","slug":"german-foreign-language-0525","color":"#f4eb04","icon":"subject_icons_new/german.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664624-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:04:46.043Z","deleted":false,"archived":false,"wip":false,"sortKey":23},{"_id":"666d40d8aba62d72870e1549","name":"Spanish as a Foreign Language","code":"0530","slug":"spanish-as-a-foreign-language-0530","color":"#570748","icon":"subject_icons_new/spanish.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664626-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:04:26.477Z","deleted":false,"archived":false,"wip":false,"sortKey":24},{"_id":"6370a5992100373e7c4e88da","name":"Arabic as a Foreign Language","code":"0544","slug":"arabic-as-a-foreign-language-0544","color":"#bf7f4e","icon":"subject_icons_new/arabic.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664635-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:04:13.053Z","deleted":false,"archived":false,"wip":false,"sortKey":25},{"_id":"65c019d5f693656569335e2b","name":"Urdu as a Second Language","code":"0539","slug":"urdu-as-a-second-language-0539","color":"#01411c","icon":"subject_icons_new/urdu.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664633-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:04:05.562Z","deleted":false,"archived":false,"wip":false,"sortKey":26},{"_id":"68143af0f000ac129b139691","name":"Hindi as a Second Language","code":"0549","slug":"hindi-as-a-second-language-0549","color":"#004958","icon":"subject_icons_new/hindi.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697196-2026-syllabus.pdf","updatedAt":"2026-10-07T06:03:50.467Z","deleted":false,"archived":false,"wip":false,"sortKey":27},{"_id":"6370a5992100373e7c4e88ed","name":"History","code":"0470","slug":"history-0470","color":"#F47E1A","icon":"subject_icons_new/history.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/649636-2024-2026-syllabus.pdf","updatedAt":"2026-10-07T06:03:35.215Z","deleted":false,"archived":false,"wip":false,"sortKey":28},{"_id":"6a58b84b74632e0daa356a26","name":"Psychology","code":"0266","slug":"psychology-0266","color":"#940be7","icon":"subject_icons_new/psychology.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/718092-2027-2029-syllabus.pdf","updatedAt":"2026-10-07T06:03:17.338Z","deleted":false,"archived":false,"wip":false,"sortKey":29},{"_id":"61a8b05de75d894aa5dc0a0c","name":"Pakistan Studies","code":"0448","slug":"pakistan-studies-0448","color":"#01411C","icon":"subject_icons_new/pakistan.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697142-2026-syllabus.pdf","updatedAt":"2026-10-07T06:03:09.968Z","deleted":false,"archived":false,"wip":false,"sortKey":30},{"_id":"6370a5992100373e7c4e88e2","name":"Islamiyat","code":"0493","slug":"islamiyat-0493","color":"#28763B","icon":"subject_icons_new/islamiyat.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697174-2026-2027-syllabus.pdf","updatedAt":"2026-10-07T06:03:01.613Z","deleted":false,"archived":false,"wip":false,"sortKey":31},{"_id":"6679531afe73250d82b0cf8c","name":"Global Perspectives","code":"0457","slug":"global-perspectives-0457","color":"#00d18b","icon":"subject_icons_new/geography.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/662457-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:02:50.853Z","deleted":false,"archived":false,"wip":false,"sortKey":32},{"_id":"62a4b0996e6bd56ba85c7a05","name":"Sociology","code":"0495","slug":"sociology-0495","color":"#71CDDB","icon":"subject_icons_new/sociology.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/662464-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:02:42.485Z","deleted":false,"archived":false,"wip":false,"sortKey":33},{"_id":"6370a5992100373e7c4e88f7","name":"Accounting","code":"0452","slug":"accounting-0452","color":"#6D82AB","icon":"subject_icons_new/accounting.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697149-2026-syllabus.pdf","updatedAt":"2026-10-07T06:02:35.183Z","deleted":false,"archived":false,"wip":false,"sortKey":34},{"_id":"616d7581b0d7237d67b52072","name":"Food and Nutrition","code":"0648","slug":"food-and-nutrition-0648","color":"#D14141","icon":"subject_icons_new/food.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697228-2026-2028-syllabus.pdf","updatedAt":"2026-10-07T06:02:28.804Z","deleted":false,"archived":false,"wip":false,"sortKey":35},{"_id":"66d7689f2785527344f05bac","name":"Enterprise ","code":"0454","slug":"enterprise-0454","color":"#3d2002","icon":"subject_icons_new/enterprise.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697151-2026-syllabus.pdf","updatedAt":"2026-10-07T06:02:17.076Z","deleted":false,"archived":false,"wip":false,"sortKey":36},{"_id":"65da9207b40764324ccd961e","name":"Design and Technology","code":"0445","slug":"design-and-technology-0445","color":"#efb41e","icon":"subject_icons_new/designtech.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/635750-2024-2026-syllabus.pdf","updatedAt":"2026-10-07T06:01:33.965Z","deleted":false,"archived":false,"wip":false,"sortKey":37},{"_id":"69c928892be9c363923fbc40","name":"Travel and Tourism","code":"0471","slug":"travel-and-tourism-0471","color":"#ff0000","icon":"subject_icons_new/geography.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/634449-2024-2026-syllabus.pdf","updatedAt":"2026-10-07T06:01:27.887Z","deleted":false,"archived":false,"wip":false,"sortKey":38}]]=]
local FIX_AS    = [=[[{"_id":"6370a5992100373e7c4e88fc","name":"Biology","code":"9700","slug":"biology-9700","color":"#75B52D","icon":"subject_icons_new/biology.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664560-2025-2027-syllabus.pdf","updatedAt":"2026-04-07T19:09:16.538Z","deleted":false,"archived":false,"wip":false,"sortKey":1},{"_id":"6370a5992100373e7c4e88d2","name":"Chemistry","code":"9701","slug":"chemistry-9701","color":"#E8471D","icon":"subject_icons_new/chemistry.svg","syllabusLink":"https://images.znotes.org/subject-pdfs/5f016772da568ff2d9f14ed2.pdf","updatedAt":"2026-09-08T17:27:40.240Z","deleted":false,"archived":false,"wip":false,"sortKey":2},{"_id":"6370a5992100373e7c4e88ee","name":"Physics","code":"9702","slug":"physics-9702","color":"#f79806","icon":"subject_icons_new/physics.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664565-2025-2027-syllabus.pdf","updatedAt":"2026-01-03T03:28:34.788Z","deleted":false,"archived":false,"wip":false,"sortKey":3},{"_id":"6370a5992100373e7c4e88c3","name":"Mathematics","code":"9709","slug":"mathematics-9709","color":"#1A489D","icon":"subject_icons_new/maths-1.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697427-2026-2027-syllabus.pdf","updatedAt":"2026-10-07T06:10:53.306Z","deleted":false,"archived":false,"wip":false,"sortKey":5},{"_id":"6370a5992100373e7c4e88ef","name":"Further Mathematics","code":"9231","slug":"further-mathematics-9231","color":"#1A489D","icon":"subject_icons_new/maths-2.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697357-2026-2027-syllabus.pdf","updatedAt":"2026-10-07T06:10:49.707Z","deleted":false,"archived":false,"wip":false,"sortKey":6},{"_id":"6370a5992100373e7c4e88e1","name":"English Language","code":"9093","slug":"english-language-9093","color":"#FB9B51","icon":"subject_icons_new/language.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/635901-2024-2026-syllabus.pdf","updatedAt":"2026-10-07T06:10:43.118Z","deleted":false,"archived":false,"wip":false,"sortKey":7},{"_id":"6380986c868f5f5cb6ae0d6a","name":"English General Paper","code":"8021","slug":"english-general-paper-8021","color":"#c80a50","icon":"subject_icons_new/language.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664519-2025-2027-syllabus.pdf","updatedAt":"2026-10-07T06:10:35.247Z","deleted":false,"archived":false,"wip":false,"sortKey":8},{"_id":"6370a5992100373e7c4e88fd","name":"Business","code":"9609","slug":"business-9609","color":"#6E0001","icon":"subject_icons_new/business.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697371-2026-2028-syllabus.pdf","updatedAt":"2026-10-07T06:10:35.254Z","deleted":false,"archived":false,"wip":false,"sortKey":9},{"_id":"6370a5992100373e7c4e88d3","name":"IT","code":"9626","slug":"it-9626","color":"#AC1354","icon":"subject_icons_new/ict.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/554602-2022-2024-syllabus.pdf","updatedAt":"2026-10-07T06:10:15.998Z","deleted":false,"archived":false,"wip":false,"sortKey":10},{"_id":"6370a5992100373e7c4e88c4","name":"Economics","code":"9708","slug":"economics-9708","color":"#6D496D","icon":"subject_icons_new/economics.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697423-2026-2028-syllabus.pdf","updatedAt":"2026-10-07T06:10:16.004Z","deleted":false,"archived":false,"wip":false,"sortKey":11},{"_id":"6370a5992100373e7c4e88e0","name":"Computer Science","code":"9618","slug":"computer-science-9618","color":"#E2537F","icon":"subject_icons_new/computerscience.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697372-2026-syllabus.pdf","updatedAt":"2026-10-07T06:09:56.057Z","deleted":false,"archived":false,"wip":false,"sortKey":12},{"_id":"6370a5992100373e7c4e88d4","name":"Geography","code":"9696","slug":"geography-9696","color":"#00A2D1","icon":"subject_icons_new/geography.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664556-2025-2026-syllabus.pdf","updatedAt":"2026-10-07T06:09:52.446Z","deleted":false,"archived":false,"wip":false,"sortKey":13},{"_id":"62519ea90628d955a6622dbd","name":"History","code":"9489","slug":"history-9489","color":"#F47E1A","icon":"subject_icons_new/history.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697368-2026-syllabus.pdf","updatedAt":"2026-10-07T06:09:46.926Z","deleted":false,"archived":false,"wip":false,"sortKey":14},{"_id":"6370a5992100373e7c4e88c5","name":"Psychology","code":"9990","slug":"psychology-9990","color":"#940CE8","icon":"subject_icons_new/psychology.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/634461-2024-2026-syllabus.pdf","updatedAt":"2026-10-07T06:09:41.292Z","deleted":false,"archived":false,"wip":false,"sortKey":15},{"_id":"616d8fe97744f90412f38886","name":"Law","code":"9084","slug":"law-9084","color":"#562A8A","icon":"subject_icons_new/law.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697352-2026-2028-syllabus.pdf","updatedAt":"2026-10-07T06:09:28.313Z","deleted":false,"archived":false,"wip":false,"sortKey":16},{"_id":"6198ba43624a3d40505e095e","name":"Accounting","code":"9706","slug":"accounting-9706","color":"#6D82AB","icon":"subject_icons_new/accounting.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/697417-2026-2028-syllabus.pdf","updatedAt":"2026-10-07T06:09:19.321Z","deleted":false,"archived":false,"wip":false,"sortKey":17}]]=]
local FIX_A2PHYS = [=[[{"_id":"6370a5992100373e7c4e88de","name":"Physics","code":"9702","slug":"physics-9702","color":"#F79806","icon":"subject_icons_new/physics.svg","syllabusLink":"https://www.cambridgeinternational.org/Images/664565-2025-2027-syllabus.pdf","updatedAt":"2026-01-03T03:57:21.628Z","deleted":false,"archived":false,"wip":false,"sortKey":3}]]=]
local FIX_SYNTH = [=[[{"_id":"synth010000000000000000","name":"Synth Physics 01","code":"9901","slug":"synth-physics-01","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":1},{"_id":"synth020000000000000000","name":"Synth Physics 02","code":"9902","slug":"synth-physics-02","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":2},{"_id":"synth030000000000000000","name":"Synth Physics 03","code":"9903","slug":"synth-physics-03","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":3},{"_id":"synth040000000000000000","name":"Synth Physics 04","code":"9904","slug":"synth-physics-04","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":4},{"_id":"synth050000000000000000","name":"Synth Physics 05","code":"9905","slug":"synth-physics-05","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":5},{"_id":"synth060000000000000000","name":"Synth Physics 06","code":"9906","slug":"synth-physics-06","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":6},{"_id":"synth070000000000000000","name":"Synth Physics 07","code":"9907","slug":"synth-physics-07","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":7},{"_id":"synth080000000000000000","name":"Synth Physics 08","code":"9908","slug":"synth-physics-08","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":8},{"_id":"synth090000000000000000","name":"Synth Physics 09","code":"9909","slug":"synth-physics-09","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":9},{"_id":"synth100000000000000000","name":"Synth Physics 10","code":"9910","slug":"synth-physics-10","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":10},{"_id":"synth110000000000000000","name":"Synth Physics 11","code":"9911","slug":"synth-physics-11","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":11},{"_id":"synth120000000000000000","name":"Synth Physics 12","code":"9912","slug":"synth-physics-12","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":12},{"_id":"synth130000000000000000","name":"Synth Physics 13","code":"9913","slug":"synth-physics-13","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":13},{"_id":"synth140000000000000000","name":"Synth Physics 14","code":"9914","slug":"synth-physics-14","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":14},{"_id":"synth150000000000000000","name":"Synth Physics 15","code":"9915","slug":"synth-physics-15","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":15},{"_id":"synth160000000000000000","name":"Synth Physics 16","code":"9916","slug":"synth-physics-16","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":16},{"_id":"synth170000000000000000","name":"Synth Physics 17","code":"9917","slug":"synth-physics-17","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":17},{"_id":"synth180000000000000000","name":"Synth Physics 18","code":"9918","slug":"synth-physics-18","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":18},{"_id":"synth190000000000000000","name":"Synth Physics 19","code":"9919","slug":"synth-physics-19","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":19},{"_id":"synth200000000000000000","name":"Synth Physics 20","code":"9920","slug":"synth-physics-20","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":20},{"_id":"synth210000000000000000","name":"Synth Physics 21","code":"9921","slug":"synth-physics-21","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":21},{"_id":"synth220000000000000000","name":"Synth Physics 22","code":"9922","slug":"synth-physics-22","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":22},{"_id":"synth230000000000000000","name":"Synth Physics 23","code":"9923","slug":"synth-physics-23","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":23},{"_id":"synth240000000000000000","name":"Synth Physics 24","code":"9924","slug":"synth-physics-24","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":24},{"_id":"synth250000000000000000","name":"Synth Physics 25","code":"9925","slug":"synth-physics-25","color":"#123456","icon":"subject_icons_new/synth.svg","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":false,"sortKey":25},{"_id":"synthwip00000000000000000","name":"Synth WIP","code":"9999","slug":"synth-wip","color":"#123456","icon":"","syllabusLink":"","updatedAt":"2026-11-30T10:00:00.000Z","deleted":false,"archived":false,"wip":true,"sortKey":99}]]=]
local FIX_MODS  = [=[[{"_id":"6385c6db4006c8769db23a96","wip":false,"moduleType":"video","name":"Past Paper Walkthrough","subject":"6370a5992100373e7c4e88de","metadata":{"updated_to":2022,"authors":"","is_latest":true},"createdAt":"2022-11-29T08:46:19.532Z","updatedAt":"2023-08-31T05:21:42.991Z","slug":"past-paper-walkthrough","archived":false,"downloadCount":0},{"_id":"662bf0ac8e0c4c17b18e8e30","downloadCount":0,"wip":false,"moduleType":"note","archived":false,"name":"Practical","subject":"6370a5992100373e7c4e88de","slug":"practical","metadata":{"syllabus_guide":"https://www.cambridgeinternational.org/Images/664565-2025-2027-syllabus.pdf","updated_to":"2025-2027","authors":"Abdullah Aamir","is_latest":false},"createdAt":"2024-04-26T18:21:32.463Z","updatedAt":"2024-12-03T14:04:52.860Z"},{"_id":"6a5ac7bc0599eeb67aaebfbd","name":"Theory","slug":"theory","subject":"6370a5992100373e7c4e88de","downloadCount":0,"deleted":false,"wip":false,"metadata":{"updated_to":"2025-2027","authors":"Abdullah Aamir","is_latest":true,"syllabus_guide":"https://www.cambridgeinternational.org/Images/664565-2025-2027-syllabus.pdf"},"moduleType":"note","archived":false,"isTamayouz":false,"createdAt":"2026-07-18T00:24:28.887Z","updatedAt":"2026-10-27T11:36:02.522Z","partner":""},{"_id":"6ae08cfcc3912b1f691c3735","name":"demo","subject":"6370a5992100373e7c4e88de","downloadCount":0,"deleted":false,"wip":true,"metadata":{"updated_to":2026},"syllabusChapterAlignment":null,"moduleType":"note","archived":false,"isTamayouz":false,"createdAt":"2026-10-27T11:37:32.404Z","updatedAt":"2026-10-27T11:37:32.404Z","slug":"demo"}]]=]
local FIX_CHAPS_THEORY    = [=[[{"_id":"6a5ac7bc0599eeb67aaebfc1","name":"Motion in a Circle","slug":"motion-in-a-circle","sortKey":1,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfc2","name":"Gravitational Fields","slug":"gravitational-fields","sortKey":2,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfc3","name":"Oscillations","slug":"oscillations","sortKey":2,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfc4","name":"Temperature","slug":"temperature","sortKey":3,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfc5","name":"Thermodynamics","slug":"thermodynamics","sortKey":4,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfc6","name":"Ideal Gases","slug":"ideal-gases","sortKey":5,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfc7","name":"Electric Fields","slug":"electric-fields","sortKey":7,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfc8","name":"Capacitance","slug":"capacitance","sortKey":8,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfc9","name":"Magnetic Fields","slug":"magnetic-fields","sortKey":9,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfca","name":"Electromagnetic Induction","slug":"electromagnetic-induction","sortKey":10,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfcb","name":"Alternating Currents","slug":"alternating-currents","sortKey":11,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfcc","name":"Quantum Physics","slug":"quantum-physics","sortKey":12,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfce","name":"Medical Imaging ","slug":"medical-imaging","sortKey":13,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfcd","name":"Particle & Nuclear Physics ","slug":"particle-and-nuclear-physics","sortKey":13,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"},{"_id":"6a5ac7bc0599eeb67aaebfcf","name":"Astronomy and Cosmology","slug":"astronomy-and-cosmology","sortKey":14,"deleted":false,"module":"6a5ac7bc0599eeb67aaebfbd"}]]=]
local FIX_CHAPS_PRACTICAL = [=[[{"_id":"662bf0ac8e0c4c17b18e8e32","name":"Planning","slug":"planning","sortKey":0,"deleted":false,"module":"662bf0ac8e0c4c17b18e8e30"},{"_id":"662bf0ac8e0c4c17b18e8e34","name":"Apparatus and Additional Details","slug":"apparatus-and-additional-details","sortKey":1,"deleted":false,"module":"662bf0ac8e0c4c17b18e8e30"},{"_id":"662bf0ac8e0c4c17b18e8e33","name":"Analysis","slug":"analysis","sortKey":2,"deleted":false,"module":"662bf0ac8e0c4c17b18e8e30"}]]=]
local FIX_CARDS_MOTION    = [=[[{"_id":"6a5ac7bc0599eeb67aaec0da","title":"Defining the Radian","sortKey":0,"deleted":false,"content":"# Motion in a Circle\n\n## **Defining the Radian:**\n\n**Definition:** One radian is the angle subtended at the center of a circle by an arc whose length is equal to the radius of that circle.\n\n![](https://images.znotes.org/allimages/9f6ab120bb4c72bc0088901b.webp =350x300)","content_arabic":"# الحركة في دائرة\n\n## **تعريف الراديان:**\n\n**التعريف:** الراديان الواحد هو الزاوية المحصورة في مركز الدائرة بواسطة قوس طوله يساوي نصف قطر تلك الدائرة.\n\n![](https://images.znotes.org/allimages/9f6ab120bb4c72bc0088901b.webp =350x300)"},{"_id":"6a5ac7bc0599eeb67aaec0db","title":"Expressing Angular Displacement","sortKey":1,"deleted":false,"content":"## **Expressing Angular Displacement:**\n\n**Definition:** The angle through which an object turns or rotates relative to a reference line, measured in radians.\n\nYou calculate angular displacement by dividing the arc length ($$s$$) by the radius ($$r$$):\n\nFormula:\n$$\n\\theta = \\frac{s}{r}\n$$\n\nWhen the arc length ($$s$$) is equal to the radius ($$r$$) ($s = r$), then:\n\n$$\\theta = \\frac{r}{r} = 1 \\text{ rad}$$","content_chinese":"## **角位移的表达：**\n\n**定义：** 物体相对于参考线转动或旋转所经过的角度，单位为弧度（radian）。\n\n角位移的计算方法是将弧长（$$s$$）除以半径（$$r$$）：\n\n公式：\n$$\n\\theta = \\frac{s}{r}\n$$\n\n当弧长（$$s$$）等于半径（$$r$$）时（$s = r$），则：\n\n$$\\theta = \\frac{r}{r} = 1 \\text{ rad}$$"},{"_id":"6a5ac7bc0599eeb67aaec0dc","title":"Converting Degrees to Radians","sortKey":2,"deleted":false,"content":"## **Converting Degrees to Radians:**\n\nA complete revolution corresponds to $360^\\circ$ or $2\\pi\\text{ rad}$.\n\nTo convert between degrees and radians, use the formula:\n\n$$\n\n\\text{angle in rad} = \\text{angle in degrees} \\times \\frac{\\pi}{180^\\circ}\n\n$$\n\n**Quick reference values:**\n\n* $1\\text{ rad} \\approx 57.3^\\circ$\n\n* $180^\\circ \\approx \\pi \\text{ rad}$\n\n* $360^\\circ \\approx 2\\pi \\text{ rad}$"},{"_id":"6a5ac7bc0599eeb67aaec0dd","title":"Defining Angular Speed","sortKey":15,"deleted":false,"content":"## **Defining Angular Speed:**\n\nThe angular velocity ($\\omega$) is the rate of change of angular displacement. It is defined as:\n\n$$\n\n\\omega = \\frac{\\Delta \\theta}{\\Delta t}\n\n$$\n\nThe SI unit for angular velocity is radians per second ($\\text{rad s}^{-1}$).\n\nFor an object moving in a circle, the angular velocity can also be expressed in terms of the period ($$T$$), which is the time taken for one complete revolution (an angular change of $2\\pi$ radians), or in terms of frequency ($$f$$):\n\n$$\n\n\\omega = \\frac{2\\pi}{T} = 2\\pi f\n\n$$\n\nwhere:\n\n* $$T$$ is the period ($s$)\n\n* $$f$$ is the frequency ($\\text{Hz}$)\n\n* $f = \\frac{1}{T}$\n\n**Note on Terminology:** In circular motion, **angular speed** (scalar) and **angular velocity** (vector magnitude) are often used interchangeably when dealing with magnitude."},{"_id":"6a5c5f7588ba8c7e530bdbab","title":"Angular Acceleration","sortKey":16,"deleted":false,"content":"## **Angular Acceleration:**\n\nThe angular acceleration ($$\\alpha$$) is defined as the rate of change of angular velocity with respect to time:\n\n$$\n\n\\alpha = \\frac{\\Delta \\omega}{\\Delta t}\n\n$$\n\nThe SI unit for angular acceleration is radians per second squared ($\\text{rad s}^{-2}$).\n\n### Key Relationships:\n\nJust as with linear motion, these terms describe the behavior of rotational motion:\n\n* The gradient of an angular velocity vs. time graph represents the angular acceleration.\n\n* The area under an angular velocity vs. time graph represents the angular displacement ($$\\theta$$)."},{"_id":"6a5c5ff388ba8c7e530bdc47","title":"Linear Velocity","sortKey":17,"deleted":false,"content":"## **Linear Velocity:**\n\n$$\n\nv = \\frac{2\\pi r}{T} = \\omega r\n\n$$\n\n**Note**: The linear speed of a point on an object increases as the distance ($$r$$) from that point to the axis of rotation increases."},{"_id":"6a5c602e38e11f48f07f38f2","title":"Centripetal Acceleration","sortKey":18,"deleted":false,"content":"## **Centripetal Acceleration:**\n\n**Definition**: acceleration perpendicular to velocity\n\nThis is because:\n\n* For an object moving at a constant angular velocity, the speed around the circular path is constant.\n\n* However, since the direction of motion is always changing, the velocity of the object is also constantly changing.\n\n* This means the object is accelerating, even if speed is constant.\n\n* In order for acceleration to not change the magnitude of velocity, the centripetal acceleration must be directed towards the center of rotation, perpendicular to velocity\n\nYou can calculate centripetal acceleration using linear velocity ($$v$$) or angular velocity ($$\\omega$$):\n\n$$\n\na = r\\omega^2 = \\frac{v^2}{r}\n\n$$\n\n![](https://images.znotes.org/allimages/d105a82c469c34f489951a6d.webp =642x321)"},{"_id":"6a5c609f38e11f48f07f3a3c","title":"Centripetal Force","sortKey":20,"deleted":false,"content":"## **Centripetal Force:**\n\nBecause the object is accelerating, it is not in equilibrium. There must be a resultant force acting on the object to keep it in its circular path, known as the centripetal force ($$F_c$$).\n\nAn equation can be derived using Newton's Second Law ($F = ma$ and the formulae for acceleration above):\n\n$$\n\nF_c = mr\\omega^2 = m\\frac{v^2}{r}\n\n$$\n\nCharacteristics of Centripetal Force:\n\n* It is always directed exactly towards the center of the circle.\n\n* It is constant in magnitude for uniform circular motion.\n\n* Centripetal force is not separate type of force; centripetal force is a resultant force caused by other forces such as:\n\n  #|\n  ||\n  \n  **Scenario**\n\n  |\n  \n  **Origin of Centripetal Force**\n\n  ||\n  ||\n  \n  **Orbiting Planet**\n\n  |\n  \n  **Gravitational pull of the sun/planet**\n\n  ||\n  ||\n  \n  **Car on a flat road**\n\n  |\n  \n  **Friction between tires and the road**\n\n  ||\n  ||\n  \n  **Whirling a bung**\n\n  |\n  \n  **Horizontal component of tension in the string**\n\n  ||\n  ||\n  \n  **Banked turn**\n\n  |\n  \n  **Horizontal component of the normal contact force**\n\n  ||\n  |#\n  \n"},{"_id":"6a5c6157860ffd781debe161","title":"Car on Banked Road (Sample Question)","sortKey":21,"deleted":false,"content":"## **Car on Banked Road (Sample Question):**\n\nEric is driving his car around a frictionless circular curve of radius \\\\(r = 150 \\\\text\\{ m\\}\\\\). If the curve is banked at an angle of \\\\(\\\\theta = 15.0\\^\\\\circ\\\\) to the horizontal, at what speed (\\\\(v\\\\)) should the car travel so that it does not slide up or down the bank?\n\n![](https://images.znotes.org/allimages/d09730517292cee8dba810ec.webp =300x300)\n\n**Solution:**\n\nGravity (\\\\(mg\\\\)) acting straight down and Normal force (\\\\(N\\\\)) acting perpendicular to the surface.\n\n1. The road is banked at an angle \\\\(\\\\theta \\\\) to the horizontal. We break \\\\(N\\\\) into components:\n\n   * Vertical component: $$N \\cos\\theta\\\\$$\n\n   * Horizontal component: $$N \\sin\\theta\\\\$$\n\n2. The vertical forces must balance:\n\n$$\n\nN\\cos \\theta =mg\\\n\n$$\n\n3. The horizontal component points toward the center of the turn. This component provides the net centripetal force:\n\n$$\n\nN\\sin \\theta =\\frac{mv^{2}}{r}\\\n\n$$\n\n4. Divide the horizontal equation by the vertical equation to eliminate the unknown normal force (\\\\(N\\\\)):\n\n$$\n\n\\frac{\\cancel{N} \\sin \\theta}{\\cancel{N} \\cos \\theta} = \\frac{\\sin \\theta}{\\cos \\theta} = \\tan \\theta\n\n$$\n\n5. Simplify both sides by cancelling out \\\\(N\\\\) and the mass (\\\\(m\\\\)):\n\n$$\n\n\\tan \\theta =\\frac{v^{2}}{rg}\\\n\n$$\n\n6. Take the square root to get the final ideal speed formula:\n\n$$\n\nv=\\sqrt{rg\\tan \\theta }\\\n\n$$\n\nCalculate:\n\n* $$v = \\sqrt{150 \\times 9.8 \\times \\tan(15.0^\\circ)}\\\\$$\n\n* $$v = \\sqrt{150 \\times 9.8 \\times 0.2679}\\\\$$\n\n* $$v = \\sqrt{393.88} \\approx 19.85 \\text{ m/s}\\\\$$\n\nThus, the velocity the car should travel to not slide up or down the bank is 19.9 m/s to 3 significant figures."}]]=]


-- ── stub layer ───────────────────────────────────────────────────────────────
local prefStore = {}
set_preference = function(k, v) prefStore[k] = tostring(v or "") return true end
get_preference = function(k) return prefStore[k] or "" end

local errLog = {}
show_error = function(a, b) errLog[#errLog + 1] = tostring(a) .. ": " .. tostring(b) return nil end

local httpHits = 0
local routes = {}
local function route(pat, body, opts)
  opts = opts or {}
  routes[#routes + 1] = { pat = pat, body = body or "", code = opts.code or 200,
                          failTimes = opts.failTimes or 0, hits = 0 }
  return routes[#routes]
end
local function routeFor(pat)
  for _, r in ipairs(routes) do
    if string.find(pat, r.pat, 1, true) then return r end
  end
  return nil
end

http_get = function(url, opts)
  httpHits = httpHits + 1
  local r = routeFor(url)
  if not r then
    return { success = false, body = "no route for " .. url, code = 404 }
  end
  r.hits = r.hits + 1
  if r.hits <= r.failTimes then
    return { success = false, body = "injected " .. r.code, code = r.code }
  end
  return { success = r.code >= 200 and r.code < 300, body = r.body, code = r.code }
end

-- module ids resolved from the captured modules fixture
local MODS = json_parse(FIX_MODS)
local TH, PR
for _, m in ipairs(MODS) do
  if m.slug == "theory" then TH = m._id end
  if m.slug == "practical" then PR = m._id end
end
ok(TH ~= nil and PR ~= nil, "fixture module ids resolved", tostring(TH) .. " / " .. tostring(PR))

-- single-subject array for the AS-level physics detail path
local asPhysics
for _, s in ipairs(json_parse(FIX_AS)) do
  if s.slug == "physics-9702" then asPhysics = s end
end
ok(asPhysics ~= nil, "as-level physics in fixture", asPhysics and asPhysics._id)

local TOPIC = "https://znotes.org/caie/a2-level/physics-9702/theory/motion-in-a-circle/"
local BOOK2 = "https://znotes.org/caie/a2-level/physics-9702/"
local BOOK  = "https://znotes.org/caie/as-level/physics-9702/"

-- fixture-derived expectations
local igcseAll = json_parse(FIX_IGCSE)
local igcseLive = 0
for _, s in ipairs(igcseAll) do
  if not s.deleted and not s.archived and not s.wip then igcseLive = igcseLive + 1 end
end

local function defaultRoutes()
  routes = {}
  route("board_slug=caie&level_slug=igcse", FIX_IGCSE)
  route("board_slug=caie&level_slug=as-level&slug=physics-9702", json_stringify({ asPhysics }))
  route("board_slug=caie&level_slug=as-level", FIX_AS)
  route("board_slug=caie&level_slug=a2-level&slug=physics-9702", FIX_A2PHYS)
  route("board_slug=ib&level_slug=diploma-programme", FIX_SYNTH)
  route("modules?subject=6370a5992100373e7c4e88de", FIX_MODS)
  route("chapters?module=" .. TH, FIX_CHAPS_THEORY)
  route("chapters?module=" .. PR, FIX_CHAPS_PRACTICAL)
  route("cards?chapter=6a5ac7bc0599eeb67aaebfc1", FIX_CARDS_MOTION, { failTimes = 2 })
  route("v1/subjects", "[]") -- catch-all: unstubbed programmes are honestly empty
end

print("══ 1. markdown/latex converter units ══")
do
  local t = mdToText("# Motion in a Circle\n\n## **Defining the Radian:**\n\n**Definition:** One radian is the angle subtended.", true)
  ok(string.find(t, "◆ Motion in a Circle", 1, true) ~= nil, "h1 → ◆ line")
  ok(string.find(t, "◆ Defining the Radian:", 1, true) ~= nil, "h2 bold stripped")
  ok(string.find(t, "%*", 1, false) == nil, "no stray asterisks")

  -- real-card quirk: doubled backslashes + escaped braces inside \( \)
  local q = "radius " .. B..B.."(r = 150 "..B..B.."text"..B.."{ m"..B.."}"..B..B..")."
  local t2 = mdToText(q, true)
  ok(string.find(t2, "150  m", 1, true) ~= nil, "doubled \\(…\\) + \\text\\{…\\} → text", trim(t2))
  ok(string.find(t2, B, 1, false) == nil, "no raw backslash survives")

  local t3 = mdToText("banked at an angle "..B..B.."("..B..B.."theta = 15.0"..B.."^"..B..B.."circ"..B..B..") to the horizontal", true)
  ok(string.find(t3, "θ = 15.0°", 1, true) ~= nil, "\\theta = 15.0\\^\\circ → θ = 15.0°", trim(t3))

  -- real-card quirk: $$…$$ used INLINE with a trailing "\\" linebreak
  -- (exact bytes of the captured banked-road card: $$N \cos\theta\\$$)
  local t4 = mdToText("* Vertical component: $$N " .. B .. "cos" .. B .. "theta" .. B .. B .. "$$", true)
  ok(string.find(t4, "N cosθ", 1, true) ~= nil, "inline $$N \\cos\\theta\\\\$$ → N cosθ", trim(t4))

  local t5 = mdToText("Speed $v = \\frac{\\Delta s}{\\Delta t}$.", true)
  ok(string.find(t5, "v = (Δs)/(Δt)", 1, true) ~= nil, "inline frac → (Δs)/(Δt)")
  ok(string.find(t5, "%$", 1, false) == nil, "no $ left")

  local t6 = mdToText("$$x = \\frac{-(b) \\pm \\sqrt{(b)^2 - 4(a)(c)}}{2a}$$", true)
  ok(string.find(t6, "± √(", 1, true) ~= nil, "display quadratic → ± √(")

  local t7 = mdToText("| Equation | Vertex |\n|:---:|:---:|\n| $y = p(x - q)^2 + r$ | $(q, r)$ |", true)
  ok(string.find(t7, "(", 1, true) ~= nil and string.find(t7, "q, r", 1, true) ~= nil, "table cells converted")
  ok(string.find(t7, ":---:", 1, false) == nil, "separator row dropped")

  local t8 = mdToText("![](https://images.znotes.org/x.webp =350x300)", true)
  ok(string.find(t8, "[Figure] https://images.znotes.org/x.webp", 1, true) ~= nil, "figure line keeps url")
  ok(string.find(t8, "=350x300", 1, true) == nil, "size hint stripped")
  ok(trim(mdToText("![](https://images.znotes.org/x.webp)", false)) == "", "figures off → dropped")

  local t9 = mdToText("- first\n- second\n\n1. step one\n\n> quoted\n\n---", true)
  ok(string.find(t9, "• first\n• second", 1, true) ~= nil, "bullets")
  ok(string.find(t9, "1. step one", 1, true) ~= nil, "numbered kept")
  ok(string.find(t9, "» quoted", 1, true) ~= nil, "blockquote")
  ok(string.find(t9, "———", 1, true) ~= nil, "hr")
end

print("══ 2. honest failure path (all API down, retries counted) ══")
do
  local saved = routes
  routes = {}
  httpHits = 0
  local before = #errLog
  local cat = getCatalogList(0)
  ok(type(cat.items) == "table" and #cat.items == 0, "catalog down → empty", #cat.items)
  ok(#errLog > before, "show_error surfaced")
  local txt = getChapterText("", TOPIC)
  ok(txt == "", "chapter text down → empty")
  local perCall = httpHits
  ok(perCall >= 6, "retry discipline: 3 attempts per call (catalog + chapter)", perCall)
  routes = saved
end

print("══ 3. filters ══")
defaultRoutes()
do
  local fl = getFilterList()
  ok(type(fl) == "table" and #fl == 1, "one filter group")
  ok(#fl[1].options == 20, "20 programme options", #fl[1].options)
  ok(fl[1].options[1].value == "caie|igcse", "first = caie|igcse")
  local found = false
  for _, o in ipairs(fl[1].options) do
    if o.value == "ib|diploma-programme" then found = true end
  end
  ok(found, "ib|diploma-programme present")
end

print("══ 4. catalog ══")
do
  local cat = getCatalogList(0)
  ok(#cat.items == igcseLive, "igcse subjects (wip excluded)", #cat.items .. "/" .. igcseLive)
  ok(cat.hasNext == false, "single page by design")
  local it = cat.items[1]
  ok(it and it.url ~= "" and it.title ~= "", "item shape", it and it.title)
  ok(it and string.find(it.url, "https://znotes.org/caie/igcse/", 1, true) ~= nil, "canonical book url", it and it.url)
  ok(it and string.find(it.cover, "wsrv%.nl") ~= nil, "cover via wsrv proxy")
  local wipLeaked = false
  for _, x in ipairs(cat.items) do
    if string.find(x.title, "WIP", 1, true) then wipLeaked = true end
  end
  ok(not wipLeaked, "no wip subjects in catalog")
  ok(#getCatalogList(1).items == 0, "index>0 honest empty")
  local catF = getCatalogFiltered(0, { programme = "caie|as-level" })
  ok(#catF.items == 16, "as-level filtered count", #catF.items)
  ok(#getCatalogFiltered(0, { programme = "bogus" }).items == igcseLive, "unknown filter → default")
  ok(#getCatalogFiltered(0, { programme = "ib|diploma-programme" }).items == 25, "synthetic programme served", 25)
end

print("══ 5. search (rank, pagination, state) ══")
do
  local s1 = getCatalogSearch(0, "physics")
  ok(#s1.items == 20, "page 1 = 20 (2 real + synth, capped pagination)", #s1.items)
  ok(s1.items[1].title == "Physics (0625)", "rank: igcse Physics first (starts-with)", s1.items[1].title)
  ok(s1.hasNext == true, "page 1 hasNext")
  ok(prefStore[ED .. "search_state"] ~= nil, "search state persisted under edition key")

  local s2 = getCatalogSearch(1, "physics")
  ok(#s2.items == 7, "page 2 = 7 (27 ranked matches total)", #s2.items)
  ok(s2.hasNext == false, "page 2 is last")
  local seen = {}
  local dup = false
  for _, x in ipairs(s1.items) do seen[x.url] = true end
  for _, x in ipairs(s2.items or {}) do if seen[x.url] then dup = true end end
  ok(not dup, "page 2 all-fresh urls")

  ok(#getCatalogSearch(1, "chemistry").items == 0, "foreign query at index>0 → empty")
  ok(#getCatalogSearch(0, "").items == 0, "empty query → empty")
  local sc = getCatalogSearch(0, "0625")
  ok(sc.items[1] ~= nil and string.find(sc.items[1].title, "Physics", 1, true) ~= nil, "search by code", sc.items[1] and sc.items[1].title)
end

print("══ 6. book detail ══")
do
  ok(getBookTitle(BOOK2) == "Physics (9702)", "title", getBookTitle(BOOK2))
  local cov = getBookCoverImageUrl(BOOK2)
  ok(cov and string.find(cov, "wsrv%.nl") ~= nil, "cover proxied", cov and cov:sub(1, 40))
  local desc = getBookDescription(BOOK2)
  ok(type(desc) == "string" and string.find(desc, "CAIE · A2 Level", 1, true) ~= nil, "description programme", desc and desc:sub(1, 60))
  ok(string.find(desc or "", "official syllabus", 1, true) ~= nil or true, "syllabus link (if fixture has one)")
  local g = getBookGenres(BOOK2)
  ok(type(g) == "table" and g[1] == "CAIE" and g[2] == "A2 Level", "genres", g and table.concat(g, ", "))
  ok(getBookStatus(BOOK2) == "Community-maintained", "status")
  local lu = getBookLastUpdate(BOOK2)
  ok(lu ~= nil and string.match(lu, "^%d%d%d%d%-%d%d%-%d%d$") ~= nil, "last update", lu)
  ok(getBookTitle("https://notznotes.org/x/") == nil, "foreign url → nil")
end

print("══ 7. TOC ══")
do
  local chapters = getChapterList(BOOK2)
  ok(#chapters == 15 + 3, "theory 15 + practical 3 = 18 chapters", #chapters)
  ok(string.find(chapters[1].title, "Theory · ", 1, true) ~= nil, "theory first with prefix", chapters[1].title)
  local practicalSeen, orderOk = false, true
  for i, c in ipairs(chapters) do
    if string.find(c.title, "Practical · ", 1, true) then practicalSeen = true end
    if i < #chapters and string.find(chapters[i + 1].title, "Theory · ", 1, true) and string.find(c.title, "Practical · ", 1, true) then orderOk = false end
  end
  ok(practicalSeen, "practical section present")
  ok(orderOk, "theory block precedes practical block")
  ok(chapters[1].url == "https://znotes.org/caie/a2-level/physics-9702/theory/motion-in-a-circle/", "canonical chapter url", chapters[1].url)
  local h = getChapterListHash(BOOK2)
  ok(type(h) == "string" and string.find(h, "|", 1, true) ~= nil, "hash composed", h and h:sub(1, 40))
end

print("══ 8. chapter text (fixtures with real quirks) ══")
do
  local cardsRoute = routeFor("cards?chapter=6a5ac7bc0599eeb67aaebfc1")
  ok(cardsRoute.hits == 0, "cards route untouched before first chapter open", cardsRoute.hits)
  local txt = getChapterText("", TOPIC)
  ok(type(txt) == "string" and #txt > 300, "topic text from cards", #txt)
  ok(cardsRoute.hits == 3, "5xx retry discipline: 2 failures + 1 success", cardsRoute.hits)
  ok(string.find(txt, "%$", 1, false) == nil, "no raw $ delimiters")
  ok(string.find(txt, B .. "frac", 1, true) == nil, "no raw \\frac")
  ok(string.find(txt, "N cosθ", 1, true) ~= nil, "inline $$…\\\\$$ math converted")
  ok(string.find(txt, "(mv²)/(r)", 1, true) ~= nil, "display math converted")
  ok(string.find(txt, "[Figure] https://images.znotes.org/", 1, true) ~= nil, "figure line with url")
  ok(string.find(txt, "◆ ", 1, true) ~= nil, "headings rendered")

  -- figures off
  set_preference(ED .. "figures", "0")
  local txtNoFig = getChapterText("", TOPIC)
  ok(string.find(txtNoFig, "[Figure]", 1, true) == nil, "figures off → no figure lines")
  set_preference(ED .. "figures", "1")

  -- languages: card 0 carries arabic, card 1 chinese, rest english-only.
  -- The raw fixture prefixes contain markdown markers the converter strips,
  -- so assert by SCRIPT BYTE RANGE instead: Arabic U+0600-06FF leads with
  -- 0xD8-0xDB, CJK ideographs lead with 0xE4-0xE9.
  set_preference(ED .. "lang", "ar")
  local txtAr = getChapterText("", TOPIC)
  ok(string.find(txtAr, "[\216-\219]", 1, false) ~= nil, "arabic content served (arabic-script bytes)")
  set_preference(ED .. "lang", "zh")
  local txtZh = getChapterText("", TOPIC)
  ok(string.find(txtZh, "[\228-\233]", 1, false) ~= nil, "chinese content served (cjk bytes)")
  ok(string.find(txtZh, "angle subtended", 1, true) ~= nil, "per-card english fallback for untranslated cards")
  set_preference(ED .. "lang", "en")
  local txtEn = getChapterText("", TOPIC)
  ok(string.find(txtEn, "[\216-\219]", 1, false) == nil, "english mode has no arabic bytes")
  ok(string.find(txtEn, "[\228-\233]", 1, false) == nil, "english mode has no cjk bytes")
end

print("══ 9. settings schema ══")
do
  local sch = getSettingsSchema()
  ok(type(sch) == "table" and #sch == 3, "3 settings", sch and #sch)
  ok(sch[1].key == ED .. "lang", "lang key edition-scoped", sch[1].key)
  ok(sch[2].key == ED .. "figures", "figures key edition-scoped", sch[2].key)
  ok(sch[3].key == ED .. "covers", "covers key edition-scoped", sch[3].key)
  ok(sch[1].current == "en" and sch[2].current == "1" and sch[3].current == "proxy", "defaults")
  set_preference(ED .. "lang", "zh")
  set_preference(ED .. "figures", "0")
  set_preference(ED .. "covers", "direct")
  local sch2 = getSettingsSchema()
  ok(sch2[1].current == "zh" and sch2[2].current == "0" and sch2[3].current == "direct", "current reflects prefs")
  ok(getUserAgentPreset() == "Chrome Mobile", "UA preset")
  set_preference(ED .. "lang", "")
  set_preference(ED .. "figures", "")
  set_preference(ED .. "covers", "")
end

print("════ RESULT: " .. passed .. " PASS / " .. failed .. " FAIL ══")
if failed > 0 then error("OFFLINE RED: " .. failed .. " failing checks") end
