-- ctan-config.lua — the CTAN packaging configuration in build.lua (#264)
--
-- Run through tests/lint/run-ctan-config.sh, which `make ctan-lint` calls.
--
-- Asserts that `l3build ctan` would package the right files under the right name
-- at the right version: the seven checks in audit() below. l3build cannot fail
-- on this itself. Its file lists are globs, and one that matches nothing
-- contributes no files and no error, so an archive with no README or no manual
-- would build and exit 0.
--
-- It loads build.lua instead of reading it, because the version is derived from
-- careerdossier-base.sty and is not in the text. Loading is safe: build.lua
-- assigns configuration and reads one file. l3build's variable defaults are not
-- loaded first, so a setting build.lua never made is nil here, which check 5
-- depends on.
--
-- audit() takes the configuration as an argument, so the self-check at the
-- bottom runs it over deliberately broken copies, each expecting its own key
-- back.
--
-- Requirements: texlua, which ships with the TeX Live that `l3build` needs. It
-- compiles nothing.

local ok_exit = 0

-- ---------------------------------------------------------------------------
-- helpers
-- ---------------------------------------------------------------------------

local function file_exists(path)
  local handle = io.open(path, "r")
  if not handle then return false end
  handle:close()
  return true
end

local function read_lines(path)
  local handle = io.open(path, "r")
  if not handle then return nil end
  local lines = {}
  for line in handle:lines() do lines[#lines + 1] = line end
  handle:close()
  return lines
end

-- A glob as l3build understands it, as a Lua pattern. Only `*` and `?` are
-- used in this repository's file lists; every other character is escaped, so
-- that the `-` and `.` of a filename cannot act as pattern operators.
local function glob_to_pattern(glob)
  local pattern = glob:gsub("[%^%$%(%)%%%.%[%]%+%-]", "%%%0")
  pattern = pattern:gsub("%*", ".*"):gsub("%?", ".")
  return "^" .. pattern .. "$"
end

local function matches_any(name, globs)
  for _, glob in ipairs(globs or {}) do
    if name:match(glob_to_pattern(glob)) then return true end
  end
  return false
end

local function is_glob(name)
  return name:match("[%*%?]") ~= nil
end

-- The .sty and .cls filenames manifest.txt lists under "The Work", from that
-- heading to the underline of the next one, as
-- tests/lint/run-version-declarations.sh parses them.
local function manifest_work(path)
  local lines = read_lines(path)
  if not lines then return nil end
  local work, inwork, underline = {}, false, false
  for _, line in ipairs(lines) do
    if not inwork then
      if line:match("^The Work%s*$") then inwork, underline = true, true end
    elseif line:match("^%-%-%-") then
      if underline then underline = false else break end
    else
      local first = line:match("^(%S+)")
      if first and (first:match("%.sty$") or first:match("%.cls$")) then
        work[#work + 1] = first
      end
    end
  end
  return work
end

-- The { date } { version } a Work file declares to LaTeX. Comment lines are
-- skipped so that prose quoting a declaration cannot satisfy the check.
local function declared_release(path)
  local lines = read_lines(path)
  if not lines then return nil end
  for _, line in ipairs(lines) do
    if not line:match("^%s*%%") then
      local date, version = line:match(
        "\\ProvidesExpl%a+%s*{[^{}]*}%s*{%s*([^{}]-)%s*}%s*{%s*([^{}]-)%s*}")
      if date then return version, date end
    end
  end
  return nil
end

-- ---------------------------------------------------------------------------
-- the audit
-- ---------------------------------------------------------------------------

-- Returns an ordered list of { key, detail } for every check that failed, and a
-- parallel list of the lines to print.
local function audit(cfg)
  local failures, report = {}, {}

  local function verdict(key, ok, detail)
    report[#report + 1] = { key = key, ok = ok, detail = detail }
    if not ok then failures[#failures + 1] = key end
  end

  -- 1. One top-level directory, named for the package, which CTAN requires.
  --    `module` is the name l3build knows this bundle by, and must agree.
  do
    local name = cfg.ctanpkg
    if type(name) ~= "string" or name == "" then
      verdict("ctanpkg", false, "ctanpkg is not set; the archive's top-level directory would be unnamed")
    elseif name ~= cfg.module then
      verdict("ctanpkg", false,
        "ctanpkg is '" .. name .. "' but module is '" .. tostring(cfg.module) .. "'; they name the same package and must agree")
    elseif not name:match("^[a-z][a-z0-9%-]*$") then
      verdict("ctanpkg", false,
        "ctanpkg '" .. name .. "' is not a plain lower-case CTAN package name")
    else
      verdict("ctanpkg", true, name)
    end
  end

  -- 2. The version the archive publishes is the Work's.
  --
  --    Read from careerdossier-statement.cls, not from the file build.lua
  --    derives it from: comparing the derivation against its own source would
  --    assert nothing. run-version-declarations.sh holds all declarations equal.
  do
    local published = cfg.uploadconfig and cfg.uploadconfig.version
    local declared = declared_release(cfg.root .. "/careerdossier-statement.cls")
    if not declared then
      verdict("version", false,
        "no \\ProvidesExplClass declaration could be read from careerdossier-statement.cls, so there is nothing to compare the published version against")
    elseif type(published) ~= "string" or published == "" then
      verdict("version", false,
        "uploadconfig.version is not set; the Work declares " .. declared)
    elseif published ~= declared then
      verdict("version", false,
        "uploadconfig.version is " .. published .. " but the Work declares " ..
        declared .. "; the archive would ship a version no source file claims")
    else
      verdict("version", true, published .. " (matches the Work)")
    end
  end

  -- 3. Every literal filename in a file list exists: a missing or misspelled
  --    entry costs the archive a file and costs the run no error. Globs are
  --    covered by check 6.
  do
    local missing = {}
    local lists = {
      { dir = cfg.textfiledir, names = cfg.textfiles,    label = "textfiles" },
      { dir = cfg.docfiledir,  names = cfg.typesetfiles, label = "typesetfiles" },
      { dir = cfg.docfiledir,  names = cfg.docfiles,     label = "docfiles" },
    }
    local checked = 0
    for _, list in ipairs(lists) do
      for _, name in ipairs(list.names or {}) do
        if not is_glob(name) then
          checked = checked + 1
          local path = cfg.root .. "/" .. list.dir .. "/" .. name
          if not file_exists(path) then
            missing[#missing + 1] = list.label .. " names " .. list.dir .. "/" .. name
          end
        end
      end
    end
    if checked == 0 then
      verdict("files", false,
        "no literal filename was checked; the file lists are empty or all globs, and this check would pass whatever they said")
    elseif #missing > 0 then
      verdict("files", false, table.concat(missing, "; "))
    else
      verdict("files", true, checked .. " named files, all present")
    end
  end

  -- 4. What CTAN looks for on receipt is in a list: a top-level README, the
  --    license text, the manifest, the changelog, the templates directory, and
  --    PDF documentation with its source. l3build derives the PDF from
  --    `typesetfiles`, so the manual's source must be there: in `docfiles` it
  --    would ship without the PDF.
  do
    local problems = {}
    local readme = cfg.ctanreadme
    if type(readme) ~= "string" or not readme:lower():match("^readme") then
      problems[#problems + 1] =
        "ctanreadme is '" .. tostring(readme) .. "', which CTAN would not accept as the top-level README"
    elseif not matches_any(readme, cfg.textfiles) then
      problems[#problems + 1] =
        "ctanreadme is " .. readme .. " but no textfiles entry carries it into the archive"
    end
    if not matches_any("LICENSE", cfg.textfiles) then
      problems[#problems + 1] = "no textfiles entry carries the LICENSE text"
    end
    if not matches_any("manifest.txt", cfg.textfiles) then
      problems[#problems + 1] =
        "no textfiles entry carries manifest.txt, which defines the Work every source file's license notice points at"
    end
    if not matches_any("CHANGELOG.md", cfg.textfiles) then
      problems[#problems + 1] = "no textfiles entry carries CHANGELOG.md"
    end
    if not matches_any("templates", cfg.textfiles) then
      problems[#problems + 1] = "no textfiles entry carries the templates directory"
    elseif lfs.attributes(cfg.root .. "/" .. cfg.textfiledir .. "/templates", "mode") ~= "directory" then
      problems[#problems + 1] = "templates is not a directory"
    end
    local manual = false
    for _, name in ipairs(cfg.typesetfiles or {}) do
      if name:match("%.tex$") then manual = true end
    end
    if not manual then
      problems[#problems + 1] =
        "no .tex source in typesetfiles, so the archive would carry no PDF documentation and no source for it"
    end
    if #problems > 0 then
      verdict("contents", false, table.concat(problems, "; "))
    else
      verdict("contents", true, "README, license, manifest, changelog, templates, and manual source all carried")
    end
  end

  -- 5. `packtdszip` was decided, not defaulted. l3build's own default is false,
  --    so the value alone cannot tell a decision from an omission; nil can. The
  --    reason for the value belongs in MAINTAINING.md, "TDS packaging".
  do
    if type(cfg.packtdszip) ~= "boolean" then
      verdict("packtdszip", false,
        "packtdszip is " .. tostring(cfg.packtdszip) ..
        "; set it explicitly, and record the reason in MAINTAINING.md")
    else
      verdict("packtdszip", true, tostring(cfg.packtdszip) .. " (set explicitly)")
    end
  end

  -- 6. Every file of the Work reaches the archive. `sourcefiles` is two globs,
  --    and a module named outside the careerdossier-* pattern would match
  --    neither.
  do
    local work = manifest_work(cfg.root .. "/manifest.txt")
    if not work or #work == 0 then
      verdict("work", false,
        "no Work files could be read from manifest.txt, so nothing was compared against sourcefiles")
    else
      local unpackaged = {}
      for _, name in ipairs(work) do
        if not matches_any(name, cfg.sourcefiles) then
          unpackaged[#unpackaged + 1] = name
        elseif not file_exists(cfg.root .. "/" .. cfg.sourcefiledir .. "/" .. name) then
          unpackaged[#unpackaged + 1] = name .. " (listed and matched, but absent)"
        end
      end
      if #unpackaged > 0 then
        verdict("work", false,
          "manifest.txt lists these under \"The Work\" but sourcefiles would not put them in the archive: " ..
          table.concat(unpackaged, ", "))
      else
        verdict("work", true, #work .. " Work files, all matched by sourcefiles")
      end
    end
  end

  -- 7. The README, the repository's own, says what CTAN asks a README to say.
  --
  --    `ctanreadme` is written by hand, so its version is a copy of the one the
  --    Work declares, compared here with the one build.lua derived. The license
  --    statement and the contact route are CTAN's "Rules about README"; the
  --    length limit keeps the file a short page. The last test is l3build's
  --    rename rule: a name that begins `README.` and is not `README.md` would
  --    reach the archive unrenamed.
  do
    local problems = {}
    local readme = cfg.ctanreadme
    local text = cfg.readme_text
    if not text and type(readme) == "string" then
      local handle = io.open(cfg.root .. "/" .. cfg.textfiledir .. "/" .. readme, "r")
      if handle then
        text = handle:read("a")
        handle:close()
      end
    end
    if not text then
      problems[#problems + 1] = "the ctanreadme file could not be read"
    else
      local version = cfg.uploadconfig and cfg.uploadconfig.version
      if type(version) ~= "string" or not text:find(version, 1, true) then
        problems[#problems + 1] =
          "it does not state the release version " .. tostring(version)
      end
      if not text:find("LaTeX Project Public License", 1, true) then
        problems[#problems + 1] = "it carries no license statement"
      end
      local tracker = cfg.uploadconfig and cfg.uploadconfig.bugtracker
      if type(tracker) ~= "string" or not text:find(tracker, 1, true) then
        problems[#problems + 1] =
          "it gives no contact route (uploadconfig.bugtracker, " .. tostring(tracker) .. ")"
      end
      local _, lines = text:gsub("\n", "")
      if lines > 120 then
        problems[#problems + 1] = "it is " .. lines .. " lines; the limit is 120"
      end
    end
    if type(readme) == "string" then
      local lower = readme:lower()
      if lower ~= "readme.md" and lower:match("^readme%.%w+") then
        problems[#problems + 1] =
          "l3build would not rename " .. readme .. " to README.md in the archive"
      end
    end
    if #problems > 0 then
      verdict("readme", false, table.concat(problems, "; "))
    else
      verdict("readme", true, "version, license, contact route, and length")
    end
  end

  return failures, report
end

-- ---------------------------------------------------------------------------
-- the real tree
-- ---------------------------------------------------------------------------

local root = arg[1] or "."

local chunk, loaderr = loadfile(root .. "/build.lua")
if not chunk then
  print("  build.lua DID NOT LOAD")
  print("    -> " .. tostring(loaderr))
  print()
  print("CTAN CONFIGURATION LINT FAILED")
  os.exit(1)
end

local loaded, runerr = pcall(chunk)
if not loaded then
  print("  build.lua RAISED AN ERROR WHILE LOADING")
  print("    -> " .. tostring(runerr))
  print()
  print("CTAN CONFIGURATION LINT FAILED")
  os.exit(1)
end

-- The configuration as build.lua left it. `textfiledir` is l3build's one
-- relevant default that build.lua does not set; every other value is nil unless
-- build.lua set it.
local function snapshot()
  return {
    root          = root,
    module        = module,
    ctanpkg       = ctanpkg,
    ctanreadme    = ctanreadme,
    packtdszip    = packtdszip,
    sourcefiledir = sourcefiledir or ".",
    textfiledir   = textfiledir or ".",
    docfiledir    = docfiledir or ".",
    sourcefiles   = sourcefiles,
    textfiles     = textfiles,
    typesetfiles  = typesetfiles,
    docfiles      = docfiles,
    uploadconfig  = uploadconfig,
  }
end

local fail = 0

print("== CTAN packaging configuration (build.lua) ==")
local failures, report = audit(snapshot())
for _, entry in ipairs(report) do
  print(string.format("  %-12s %-8s %s",
    entry.key, entry.ok and "OK" or "FAILED", entry.detail))
end
if #failures > 0 then fail = 1 end

-- ---------------------------------------------------------------------------
-- self-check
-- ---------------------------------------------------------------------------
--
-- One deliberately broken copy per case.

print()
print("== self-check (the lint's own failure modes) ==")

-- Shallow copies of the tables a mutation touches, so one case cannot leak into
-- the next. A nil source copies to an empty table, so that the self-check still
-- reports a verdict when the real configuration is already broken.
local function copy(source)
  local result = {}
  for key, value in pairs(source or {}) do result[key] = value end
  return result
end

local function break_it(mutate)
  local cfg = snapshot()
  cfg.textfiles    = copy(cfg.textfiles)
  cfg.sourcefiles  = copy(cfg.sourcefiles)
  cfg.typesetfiles = copy(cfg.typesetfiles)
  cfg.uploadconfig = copy(cfg.uploadconfig)
  mutate(cfg)
  return cfg
end

local function self_check(label, expected, mutate)
  local broken = break_it(mutate)
  local got = audit(broken)
  local found = false
  for _, key in ipairs(got) do
    if key == expected then found = true end
  end
  if found then
    print("  " .. label .. " rejected as intended (" .. expected .. ")")
  elseif #got == 0 then
    print("  " .. label .. " WAS ACCEPTED; the '" .. expected .. "' check did not fire")
    fail = 1
  else
    print("  " .. label .. " FAILED FOR THE WRONG REASON: expected '" .. expected ..
      "', got '" .. table.concat(got, ", ") .. "'")
    fail = 1
  end
end

self_check("stale version",      "version",    function(c) c.uploadconfig.version = "0.0.1-stale" end)
self_check("missing textfile",   "files",      function(c) c.textfiles[#c.textfiles + 1] = "NO-SUCH-FILE.md" end)
-- Each drops one entry and keeps the rest, so only its own test can fire.
for _, case in ipairs({
  { "README dropped",    ctanreadme },
  { "LICENSE dropped",   "LICENSE" },
  { "manifest dropped",  "manifest.txt" },
  { "CHANGELOG dropped", "CHANGELOG.md" },
  { "templates dropped", "templates" },
}) do
  local label, name = case[1], case[2]
  self_check(label, "contents", function(c)
    local kept = {}
    for _, entry in ipairs(c.textfiles) do
      if entry ~= name then kept[#kept + 1] = entry end
    end
    c.textfiles = kept
  end)
end
self_check("templates not a directory", "contents", function(c) c.textfiledir = "doc" end)
self_check("manual dropped",     "contents",   function(c) c.typesetfiles = { } end)
self_check("packtdszip unset",   "packtdszip", function(c) c.packtdszip = nil end)
self_check("package renamed",    "ctanpkg",    function(c) c.ctanpkg = "career-dossier" end)
self_check("Work file unmatched", "work",      function(c) c.sourcefiles = { "careerdossier-*.sty" } end)
self_check("README version stale", "readme",   function(c) c.readme_text = "Version 0.0.1\nLaTeX Project Public License\n" .. c.uploadconfig.bugtracker end)
self_check("README without license", "readme", function(c) c.readme_text = c.uploadconfig.version .. "\n" .. c.uploadconfig.bugtracker end)
self_check("README without contact", "readme", function(c) c.readme_text = c.uploadconfig.version .. "\nLaTeX Project Public License\n" end)
self_check("README too long",    "readme",     function(c) c.readme_text = c.uploadconfig.version .. " LaTeX Project Public License " .. c.uploadconfig.bugtracker .. string.rep("\n", 121) end)
self_check("README not renamed", "readme",     function(c) c.ctanreadme = "README.ctan.md" end)

print()
if fail == 0 then
  print("CTAN CONFIGURATION LINT PASSED")
else
  print("CTAN CONFIGURATION LINT FAILED")
end
os.exit(fail == 0 and ok_exit or 1)
