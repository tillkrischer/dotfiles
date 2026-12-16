local home = assert(os.getenv("HOME"))
local state_home = os.getenv("XDG_STATE_HOME")
if not state_home or state_home == "" then state_home = home .. "/.local/state" end
local state_dir = state_home .. "/rex"
-- Remembers which session was opened for which folder: { [directory] = session_id }.
local registry_path = state_dir .. "/session-picker.json"

local function call(method, args)
  local result, err = rex.call(method, args)
  if err then error(err, 0) end
  return result
end

local function exec(argv, options)
  local result, err = rex.exec(argv, options)
  if not result then error(err, 0) end
  if not result.ok then
    local message = result.stderr:gsub("%s+$", "")
    error(message ~= "" and message or (argv[1] .. " exited with status " .. result.code), 0)
  end
  return result.stdout
end

local function load_registry()
  local file = io.open(registry_path, "r")
  if not file then return {} end
  local contents = file:read("*a")
  file:close()
  local registry = contents and rex.json.decode(contents)
  return type(registry) == "table" and registry or {}
end

local function save_registry(registry)
  exec({ "/bin/mkdir", "-p", state_dir })
  local contents = assert(rex.json.encode(registry))
  local temporary_path = registry_path .. ".tmp"
  local file = assert(io.open(temporary_path, "w"))
  file:write(contents, "\n")
  file:close()
  assert(os.rename(temporary_path, registry_path))
end

local function folder_name(path)
  return path:match("([^/]+)$") or "/"
end

local function create_session(label, cwd)
  local session = call("session.create", {
    label = label,
    initial_windows = {{ window_label = "Terminal", layout = rex.layout.block{
      flavor = "com.superlogical.terminal.shell", options = { cwd = cwd },
    } }},
  })
  return session.session_id
end

-- Fuzzy picker: existing sessions first, then zoxide folders.
-- Picking a folder reuses the session opened for it earlier, else creates one.
-- Typing a name that matches nothing creates a new session in ~.
rex.action{
  name = "session_picker",
  title = "Pick or Create Session…",
  category = "Session",
  keywords = "fzf fuzzy switch session new create zoxide folder project",
  run = function()
    local sessions = call("session.list", {}).sessions or {}
    local registry = load_registry()

    -- Drop registry entries whose session is gone; index the rest by session.
    local live, folder_of = {}, {}
    for _, session in ipairs(sessions) do live[session.session_id] = true end
    for directory, id in pairs(registry) do
      if live[id] then folder_of[id] = directory else registry[directory] = nil end
    end

    local items = {}
    for _, session in ipairs(sessions) do
      local id = session.session_id
      items[#items + 1] = {
        id = id,
        title = session.label or id,
        subtitle = folder_of[id],
        icon = "terminal",
      }
    end

    local ok, directories = pcall(exec, { home .. "/.local/bin/zoxide", "query", "-l" })
    if ok then
      for directory in directories:gmatch("[^\n]+") do
        if #items >= 2000 then break end
        -- Folders that already have a live session are listed as that session.
        if not registry[directory] then
          items[#items + 1] = {
            id = directory,
            title = folder_name(directory),
            subtitle = directory,
            icon = "folder",
          }
        end
      end
    end

    local answer, reason, detail = rex.ui.pick{
      title = "Sessions",
      placeholder = "Filter sessions and folders, or type a name to create a session",
      confirm = "Create session",
      items = items,
      allow_other = true,
    }
    if not answer then
      if reason == "cancelled" or reason == "busy" then return end
      error("Session picker could not finish: " .. (detail or reason or "no answer"), 0)
    end

    local target
    if type(answer) == "table" then
      local name = (answer.text or ""):gsub("^%s+", ""):gsub("%s+$", "")
      if name == "" then return end
      target = create_session(name, home)
    elseif answer:sub(1, 1) == "/" then
      target = create_session(folder_name(answer), answer)
      registry[answer] = target
    else
      target = answer
    end

    save_registry(registry)
    rex.client.queue("session.select", { session_id = target })
  end,
}

rex.bind("cmd+n", "session_picker")
