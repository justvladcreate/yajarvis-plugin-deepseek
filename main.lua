-- DeepSeek: текстовая модель (LLM) для YaJarvis через официальный API.
-- Плагин собран для режима «Свой пайплайн (STT → LLM → TTS)»: там DeepSeek —
-- основной мозг диалога на шаге LLM, а STT и TTS только слушают и озвучивают.
-- Даёт только текстовую модель (provides = "llm"); голосовые движки не затрагивает.
local API_BASE = "https://api.deepseek.com"
local DEFAULT_MODEL = "deepseek-flash"
local MODELS_TIMEOUT_MS = 9000
local BALANCE_TIMEOUT_MS = 7000
local MAX_MESSAGE = 480
local HOW_TO_MESSAGE = "DeepSeek собран для режима «Свой пайплайн (STT → LLM → TTS)». Откройте профиль ассистента → вкладка «Модель» → выберите «Свой пайплайн (STT → LLM → TTS)». В поле «2. Текстовая модель (LLM)» выберите DeepSeek. Для STT и TTS выберите провайдеров там же: встроенные ElevenLabs/OpenAI или плагины. В живых режимах (Gemini Live, GPT-Live, Grok Voice, ElevenLabs) DeepSeek не заменяет голосовой движок."

local function trim(s)
return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function deepseek_model(name)
name = trim(name)
if name:match("^deepseek%-[%w%.%-_]+$") then
return name
end
return nil
end

local function short(s, n)
s = tostring(s or ""):gsub("%s+", " ")
local len = utf8.len(s)
if len and len > n then
local cut = utf8.offset(s, n + 1)
if cut then
return string.sub(s, 1, cut - 1) .. "…"
end
end
return s
end

local STORE_MODEL_KEY = "selected_model"
local FALLBACK_MODELS = { "deepseek-flash", "deepseek-v4-pro" }

local function settings()
return jarvis.settings or {}
end

local function stored_model()
if type(jarvis.store) ~= "table" then
return nil
end
local ok, value = pcall(jarvis.store.get, STORE_MODEL_KEY)
if ok then
return deepseek_model(value)
end
return nil
end

local function save_model(name)
if type(jarvis.store) ~= "table" then
return false
end
local ok = pcall(jarvis.store.set, STORE_MODEL_KEY, name)
return ok
end

local function default_model(cfg)
return stored_model() or deepseek_model((cfg or settings()).model) or DEFAULT_MODEL
end

local function refresh_status(cfg)
local c = cfg or settings()
local key = trim(c.api_key)
if key == "" then
jarvis.status("Укажите API-ключ DeepSeek")
else
jarvis.status("Готов · " .. default_model(c) .. " · Свой пайплайн")
end
end

-- Один запрос к API. Возвращает response, decoded, network_error.
local function api_request(key, method, path, timeout_ms)
local opts = {
method = method,
headers = {
["Authorization"] = "Bearer " .. key,
["Content-Type"] = "application/json",
},
timeout_ms = timeout_ms,
}
local ok, response = pcall(jarvis.fetch, API_BASE .. path, opts)
if not ok then
return nil, nil, tostring(response)
end
local data = nil
if type(response) == "table" and response.ok and type(response.body) == "string" and response.body ~= "" then
local decoded, value = pcall(jarvis.json.decode, response.body)
if decoded and type(value) == "table" then
data = value
end
end
return response, data, nil
end

local function api_error(response, data, fallback)
if type(data) == "table" and type(data.error) == "table" and type(data.error.message) == "string" and data.error.message ~= "" then
return short(data.error.message, 120)
end
if type(response) == "table" then
return "HTTP " .. tostring(response.status or "?") .. (fallback and (": " .. short(fallback, 120)) or "")
end
return short(fallback or "неизвестная ошибка", 120)
end

local function check_connection()
local cfg = settings()
local key = trim(cfg.api_key)
if key == "" then
return "API-ключ DeepSeek не указан. Вставьте ключ в настройках плагина."
end

local response, data, neterr = api_request(key, "GET", "/models", MODELS_TIMEOUT_MS)
if neterr then
return "Нет связи с api.deepseek.com: " .. short(neterr, 100) .. ". Проверьте подключение к интернету и доступность API."
end
if type(response) ~= "table" or not response.ok then
local status = type(response) == "table" and response.status or nil
if status == 401 or status == 403 then
return "Ключ DeepSeek не принят (HTTP " .. tostring(status) .. "). Проверьте API-ключ в настройках плагина."
end
return "DeepSeek ответил ошибкой: " .. api_error(response, data, type(response) == "table" and response.body or nil)
end

local models = {}
if type(data) == "table" and type(data.data) == "table" then
for _, item in ipairs(data.data) do
if type(item) == "table" and type(item.id) == "string" and item.id ~= "" then
models[#models + 1] = item.id
end
end
end

local parts = { "Ключ DeepSeek работает." }
if #models > 0 then
parts[#parts + 1] = "Модели: " .. table.concat(models, ", ", 1, math.min(#models, 5)) .. "."
end

local configured = default_model(cfg)
local present = false
for _, id in ipairs(models) do
if id == configured then
present = true
break
end
end
if #models > 0 and not present then
parts[#parts + 1] = "Модель «" .. short(configured, 40) .. "» не найдена в списке — проверьте настройку."
end

local bresp, bdata = api_request(key, "GET", "/user/balance", BALANCE_TIMEOUT_MS)
if type(bresp) == "table" and bresp.ok and type(bdata) == "table" then
if bdata.is_available == false then
parts[#parts + 1] = "Баланс: API недоступен (пополните баланс)."
elseif type(bdata.balance_infos) == "table" and #bdata.balance_infos > 0 then
local balances = {}
for _, b in ipairs(bdata.balance_infos) do
if type(b) == "table" and b.total_balance ~= nil then
balances[#balances + 1] = tostring(b.total_balance) .. " " .. tostring(b.currency or "")
end
end
if #balances > 0 then
parts[#parts + 1] = "Баланс: " .. table.concat(balances, ", ") .. "."
end
end
end

parts[#parts + 1] = "DeepSeek становится основным мозгом только в режиме «Свой пайплайн (STT → LLM → TTS)» — выберите его на шаге «2. Текстовая модель (LLM)»."

local message = table.concat(parts, " ")
if #message > MAX_MESSAGE then
message = short(message, MAX_MESSAGE)
end
return message
end

local function available_models(key)
local models = {}
if key ~= "" then
local response, data = api_request(key, "GET", "/models", MODELS_TIMEOUT_MS)
if type(response) == "table" and response.ok and type(data) == "table" and type(data.data) == "table" then
for _, item in ipairs(data.data) do
if type(item) == "table" and type(item.id) == "string" and deepseek_model(item.id) then
models[#models + 1] = item.id
end
end
end
end
if #models == 0 then
for _, id in ipairs(FALLBACK_MODELS) do
models[#models + 1] = id
end
end
local seen, out = {}, {}
for _, id in ipairs(models) do
if not seen[id] then
seen[id] = true
out[#out + 1] = id
end
end
return out
end

local function select_model(req)
local step = trim(type(req) == "table" and req.step or "")
local value = trim(type(req) == "table" and req.value or "")
if step == "model" then
local chosen = deepseek_model(value)
if not chosen then
return { message = "Не удалось выбрать модель: допустимы модели DeepSeek (например, deepseek-flash или deepseek-v4-pro)." }
end
if not save_model(chosen) then
return { message = "Не удалось сохранить выбранную модель в хранилище плагина." }
end
refresh_status()
return { message = "Выбрана модель DeepSeek: " .. chosen .. ". Она применяется в «Своём пайплайне (STT → LLM → TTS)» на шаге LLM, если в профиле не указана другая модель DeepSeek." }
end

local cfg = settings()
local key = trim(cfg.api_key)
if key == "" then
return { message = "Сначала укажите API-ключ DeepSeek в настройках плагина. Плагин собран для режима «Свой пайплайн (STT → LLM → TTS)»." }
end

local models = available_models(key)
local current = default_model(cfg)
local function option_for(id)
return { value = id, label = id == current and (id .. " (сейчас)") or id }
end
local options = {}
local has_current = false
for _, id in ipairs(models) do
if id == current then
has_current = true
break
end
end
if has_current then
options[#options + 1] = option_for(current)
end
for _, id in ipairs(models) do
if id ~= current then
options[#options + 1] = option_for(id)
end
end
if #options == 0 then
options[1] = option_for(DEFAULT_MODEL)
end
return {
message = "Текущая модель: " .. current .. ". Выберите модель DeepSeek для «Своего пайплайна (STT → LLM → TTS)»:",
prompt = { step = "model", type = "select", label = "Модель DeepSeek", options = options },
}
end

return {
init = function()
refresh_status()
end,

configure = function(cfg)
refresh_status(cfg)
end,

chat = function(request)
local cfg = settings()
local key = trim(cfg.api_key)
if key == "" then
error("Укажите API-ключ DeepSeek в настройках плагина")
end

-- Плагин собран для «Своего пайплайна», но если его всё же выбрали как
-- текстовую модель в живом режиме, ядро может передать в request.model имя
-- голосовой модели (например, gpt-live-...). Для DeepSeek принимаем только
-- модели deepseek-*.
local model = deepseek_model(request.model) or stored_model() or deepseek_model(cfg.model) or DEFAULT_MODEL

local payload = {
model = model,
messages = request.messages,
}
if request.tools and #request.tools > 0 then
payload.tools = request.tools
end

local ok, response = pcall(jarvis.fetch, API_BASE .. "/chat/completions", {
method = "POST",
headers = {
["Authorization"] = "Bearer " .. key,
["Content-Type"] = "application/json",
},
body = jarvis.json.encode(payload),
})
if not ok then
error("Нет связи с api.deepseek.com: " .. short(response, 140) .. ". Проверьте подключение к интернету и доступность API.")
end
if type(response) ~= "table" or not response.ok then
local status = type(response) == "table" and response.status or nil
if status == 401 or status == 403 then
error("Ключ DeepSeek не принят (HTTP " .. tostring(status) .. "). Проверьте API-ключ в настройках плагина.")
end
local body = type(response) == "table" and response.body or nil
error("DeepSeek HTTP " .. tostring(status or "?") .. ": " .. short(body, 200))
end

local decoded, data = pcall(jarvis.json.decode, response.body or "")
if not decoded or type(data) ~= "table" then
error("DeepSeek вернул некорректный ответ")
end
if type(data.error) == "table" and data.error.message then
error("DeepSeek: " .. tostring(data.error.message))
end

local message = type(data.choices) == "table" and data.choices[1] and data.choices[1].message
if type(message) ~= "table" then
error("DeepSeek вернул пустой ответ")
end

if type(message.tool_calls) == "table" and #message.tool_calls > 0 then
local calls = {}
for i, call in ipairs(message.tool_calls) do
local fn = type(call) == "table" and call["function"] or {}
calls[i] = {
id = call.id or ("call_" .. tostring(i)),
name = fn.name,
arguments = type(fn.arguments) == "string" and fn.arguments or jarvis.json.encode(fn.arguments or {}),
}
end
return {
text = type(message.content) == "string" and message.content or "",
tool_calls = calls,
}
end

local content = message.content
if type(content) ~= "string" or content == "" then
error("DeepSeek вернул пустое сообщение")
end
return content
end,

panel_action = function(req)
local action = trim(type(req) == "table" and req.action or "")
if action == "how-to" then
return { message = HOW_TO_MESSAGE }
end
if action == "check" then
return { message = check_connection() }
end
if action == "select-model" then
return select_model(req)
end
error("Неизвестное действие: " .. tostring(action))
end,
}
