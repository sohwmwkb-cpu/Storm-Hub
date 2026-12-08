--// Storm Hub V7 - Red Edition (Updated)
--// LocalScript داخل StarterPlayer > StarterPlayerScripts

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

--==================================================
-- SFX: صوت مميز للسكربت (مؤثرات كهربائية)
-- ملاحظة: المعرّفات (IDs) من مكتبة Roblox العامة وقد لا تتوفر بكل الحسابات؛
-- أي خطأ بالتشغيل يُبتلع بصمت عبر pcall ولا يوقف السكربت.
--==================================================
local SFX_IDS = {
	Spark  = "rbxassetid://5763955627",  -- شرارة قصيرة (نقرات الواجهة والبرق الخفيف)
	Zap    = "rbxassetid://154215083",   -- صعقة حادة (ضربة برق)
	Surge  = "rbxassetid://6140509653",  -- موجة طاقة (بدء التحميل / الذروة)
	Hum    = "rbxassetid://9114383405",  -- طنين كهربائي عميق (خلفية التحميل)
}

local SFXVolume = 1

local function PlaySFX(Key, Vol, Pitch, Looped)
	local Id = SFX_IDS[Key]
	if not Id then return nil end
	local S
	pcall(function()
		S = Instance.new("Sound")
		S.SoundId = Id
		S.Volume = (Vol or .5) * SFXVolume
		S.PlaybackSpeed = Pitch or 1
		S.Looped = Looped or false
		S.Parent = SoundService
		S:Play()
		if not Looped then
			S.Ended:Connect(function() S:Destroy() end)
			Debris:AddItem(S, 6)
		end
	end)
	return S
end
local Lighting = game:GetService("Lighting")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")

if not game:IsLoaded() then game.Loaded:Wait() end
while not Players.LocalPlayer do task.wait() end
local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")
while not workspace.CurrentCamera do task.wait() end
local Camera = workspace.CurrentCamera

--==================================================
-- THEME + SETTINGS
--==================================================

local ACCENT = Color3.fromRGB(255,35,55)
local ACCENT_DARK = Color3.fromRGB(110,12,24)
local ACCENT_SOFT = Color3.fromRGB(255,120,134)
local TEXT = Color3.fromRGB(255,235,237)
local MUTED = Color3.fromRGB(196,138,146)
local BG = Color3.fromRGB(11,4,6)
local PANEL = Color3.fromRGB(24,9,12)
local PANEL2 = Color3.fromRGB(40,14,19)
local FONT = Enum.Font.GothamBold
local FONT_BLACK = Enum.Font.GothamBlack

local NormalSpeed = 16
local NormalJump = 50
local OrigGravity = workspace.Gravity

local Cfg = {
	Aim = false,
	Lock = false,
	HoldAim = false,
	TeamCheck = true,
	WallCheck = false,
	ShowFOV = true,
	FOV = 220,
	Smooth = 75,
	Part = "Head",

	ESP = false,
	ESPHighlight = true,
	ESPInfo = true,
	ESPDist = 2000,

	Speed = false,
	SpeedValue = 16,
	Jump = false,
	JumpValue = 50,
	Fly = false,
	FlySpeed = 60,
	Noclip = false,
	InfJump = false,
	Gravity = false,
	GravityValue = 100,

	Fullbright = false,
	CamFOV = false,
	CamFOVValue = 90,
	AntiAFK = true,

	AimMode = "Camera",
	Priority = "Cross",
	AimDist = 1500,
	Pred = 0,
	LockGrace = 350,
	NPCAim = false,
	Trigger = false,
	TriggerDelay = 60,

	ESPBox = false,
	ESPTracer = false,
	ESPTeam = false,
	NPCESP = false,

	SpeedMode = "Walk",
	Bhop = false,
	ClickTP = false,
	Spectate = false,

	NoFog = false,
	TimeLock = false,
	TimeValue = 14,
	Xray = false,
	Zoom = false,

	Silent = false,
	SilentChance = 100,
	Hitbox = false,
	HitboxSize = 8,
}

--==================================================
-- HELPERS
--==================================================

--==================================================
-- LANGUAGE / THEME / SAVE REGISTRIES
--==================================================

local TrackTheme = false
local Themed = {}
local ThemeHooks = {}
local Localized = {}
local LangHooks = {}
local CurLang = "ar"
local Dirty = false
local Alive = true
local SaveState = {Auto = true}

local function MarkDirty()
	Dirty = true
end

-- النص الأصلي (العربي) مقسّم إلى مجموعات. كل لغة لازم تتبع نفس الترتيب والعدد.
local GroupSizes = {6,13,12,4,10,6,8,5,4,6,4,39,8}

local SRC = {
	{"التصويب","الرؤية","اللاعب","العالم","الإعدادات","المعلومات"},
	{"الفلاتر","المدى والنعومة","كشف اللاعبين","السرعة","القفز","الطيران","الفيزياء","الرؤية والإضاءة","أدوات","اللغة","اللون","حفظ البيانات","اختصارات"},
	{"تفعيل التصويب","قفل الهدف","التصويب بالضغط (كليك يمين)","تجاهل أفراد فريقي","فحص الجدران","جزء الهدف","الرأس","الجسم","المركز","إظهار الدائرة","مدى التصويب","نعومة التصويب"},
	{"تفعيل الكشف","توهج الجسم","الاسم والمسافة والصحة","أقصى مسافة للكشف"},
	{"تفعيل السرعة","قيمة السرعة","تفعيل القفز","قوة القفز","قفز لا نهائي","تفعيل الطيران","سرعة الطيران","اختراق الجدران (Noclip)","تغيير الجاذبية","قيمة الجاذبية"},
	{"إضاءة كاملة (Fullbright)","تغيير زاوية الكاميرا","زاوية الكاميرا","منع الطرد لعدم النشاط","إعادة إحياء الشخصية","إعادة الدخول للسيرفر"},
	{"أحمر","أخضر","أزرق","حفظ تلقائي","حفظ الآن","حذف البيانات المحفوظة","تم الحفظ","تم الحذف"},
	{"المطور  •  Storm Hub V7","إخفاء / إظهار الواجهة","طيران: أعلى / أسفل","إلغاء تحميل السكربت","RightShift = إخفاء"},
	{"إغلاق Storm Hub؟","سيتم إيقاف كل الميزات","إغلاق","إلغاء"},
	{"تهيئة النظام","فحص البيئة","تحميل الوحدات","بناء الواجهة","ربط الأحداث","جاهز"},
	{"RightShift لإخفاء وإظهار الواجهة","اسحب الهيدر لتحريك النافذة","زر — يحوّل الواجهة إلى أيقونة عائمة","الطيران: Space للأعلى و Ctrl للأسفل"},
	{"ميزات متقدمة","الإطلاق التلقائي (Trigger)","تأخير الإطلاق","استهداف الشخصيات الآلية (NPC)","توقّع حركة الهدف","أقصى مسافة للتصويب","طريقة التصويب","الكاميرا","الماوس","أولوية الهدف","الأقرب للمؤشر","الأقرب مسافة","الأقل صحة","صناديق الكشف (Box)","خطوط الكشف (Tracers)","كشف الشخصيات الآلية (NPC)","ألوان الفرق","التنقل","طريقة السرعة","عادية","انتقال","قفز تلقائي (Bhop)","انتقال بالنقر (Ctrl + كليك)","حفظ الموقع","الانتقال للموقع المحفوظ","اللاعبين","انتقال لأقرب لاعب","انتقال للاعب التالي","مراقبة أقرب لاعب","الأداء والبيئة","إزالة الضباب","تثبيت الوقت","الوقت","كشف الجدران (X-Ray)","فتح حدود الكاميرا","تخفيف الجرافيكس (FPS)","السيرفر","تغيير السيرفر","نسخ JobId"},
	{"الاستهداف التلقائي","استهداف الهدف (Silent Aim)","نسبة الإصابة","توسيع صناديق الإصابة (Hitbox)","حجم الصندوق","دفع","ذكي","مهلة ثبات القفل عند انقطاع الرؤية"},
}

local SrcIndex = {}
for G,Grp in ipairs(SRC) do
	for P,S in ipairs(Grp) do
		SrcIndex[S] = {G, P}
	end
end

local Langs = {}

local function AddLang(Code, G)
	for I,Size in ipairs(GroupSizes) do
		if G[I] and #G[I] ~= Size then
			warn("Storm Hub: language '" .. Code .. "' group " .. I .. " size mismatch")
		end
	end
	Langs[Code] = G
end

local LangList = {
	{"ar","العربية"}, {"en","English"}, {"es","Español"}, {"fr","Français"},
	{"de","Deutsch"}, {"pt","Português"}, {"ru","Русский"}, {"tr","Türkçe"},
	{"zh","简体中文"}, {"ja","日本語"}, {"ko","한국어"}, {"hi","हिन्दी"},
	{"id","Indonesia"}, {"it","Italiano"},
}

AddLang("en", {
	{"Aim","Visuals","Player","World","Settings","Info"},
	{"Filters","Range & Smoothing","Player ESP","Speed","Jump","Fly","Physics","Vision & Lighting","Tools","Language","Color","Save Data","Shortcuts"},
	{"Enable Aim","Lock Target","Hold to Aim (Right Click)","Ignore Teammates","Wall Check","Target Part","Head","Body","Center","Show Circle","Aim Range","Aim Smoothness"},
	{"Enable ESP","Body Glow","Name, Distance & Health","Max ESP Distance"},
	{"Enable Speed","Speed Value","Enable Jump","Jump Power","Infinite Jump","Enable Fly","Fly Speed","Noclip","Change Gravity","Gravity Value"},
	{"Fullbright","Change Camera FOV","Camera FOV","Anti-AFK","Respawn Character","Rejoin Server"},
	{"Red","Green","Blue","Auto Save","Save Now","Delete Saved Data","Saved","Deleted"},
	{"Developer  •  Storm Hub V7","Hide / Show Menu","Fly: Up / Down","Unload Script","RightShift = Hide"},
	{"Close Storm Hub?","All features will be turned off","Close","Cancel"},
	{"Initializing","Scanning environment","Loading modules","Building interface","Binding events","Ready"},
	{"Press RightShift to hide or show the menu","Drag the header to move the window","The — button turns the menu into a floating icon","Fly: Space goes up, Ctrl goes down"},
	{"Advanced","Auto Fire (Trigger)","Fire Delay","Target NPCs","Target Prediction","Max Aim Distance","Aim Method","Camera","Mouse","Target Priority","Closest to Cursor","Closest Distance","Lowest Health","ESP Boxes","ESP Tracers","ESP NPCs","Team Colors","Movement","Speed Method","Normal","Teleport","Auto Bunny Hop","Click Teleport (Ctrl + Click)","Save Position","Teleport to Saved Position","Players","Teleport to Nearest Player","Teleport to Next Player","Spectate Nearest Player","Performance & Environment","Remove Fog","Lock Time","Time of Day","X-Ray (See Through Walls)","Unlock Camera Zoom","Boost FPS (Lower Graphics)","Server","Server Hop","Copy JobId"},
	{"Auto Targeting","Silent Aim (Hit Any Target)","Hit Chance","Hitbox Expander","Hitbox Size","Push","Smart","Lock Grace (Line-of-Sight Loss)"},
})

AddLang("es", {
	{"Apuntado","Visuales","Jugador","Mundo","Ajustes","Info"},
	{"Filtros","Alcance y suavidad","Detección de jugadores","Velocidad","Salto","Vuelo","Física","Visión e iluminación","Herramientas","Idioma","Color","Guardar datos","Atajos"},
	{"Activar apuntado","Fijar objetivo","Apuntar al mantener (clic derecho)","Ignorar compañeros","Comprobar paredes","Parte objetivo","Cabeza","Cuerpo","Centro","Mostrar círculo","Alcance de apuntado","Suavidad de apuntado"},
	{"Activar detección","Brillo del cuerpo","Nombre, distancia y salud","Distancia máx. de detección"},
	{"Activar velocidad","Valor de velocidad","Activar salto","Fuerza de salto","Salto infinito","Activar vuelo","Velocidad de vuelo","Atravesar paredes (Noclip)","Cambiar gravedad","Valor de gravedad"},
	{"Iluminación total (Fullbright)","Cambiar campo de visión","Campo de visión","Evitar expulsión por inactividad","Reaparecer personaje","Reentrar al servidor"},
	{"Rojo","Verde","Azul","Guardado automático","Guardar ahora","Borrar datos guardados","Guardado","Borrado"},
	{"Desarrollador  •  Storm Hub V7","Ocultar / mostrar menú","Vuelo: arriba / abajo","Descargar script","RightShift = Ocultar"},
	{"¿Cerrar Storm Hub?","Se desactivarán todas las funciones","Cerrar","Cancelar"},
	{"Iniciando sistema","Analizando entorno","Cargando módulos","Construyendo interfaz","Enlazando eventos","Listo"},
	{"RightShift para ocultar o mostrar el menú","Arrastra la cabecera para mover la ventana","El botón — convierte el menú en un icono flotante","Vuelo: Espacio sube, Ctrl baja"},
})

AddLang("fr", {
	{"Visée","Visuels","Joueur","Monde","Paramètres","Infos"},
	{"Filtres","Portée et fluidité","Détection des joueurs","Vitesse","Saut","Vol","Physique","Vision et lumière","Outils","Langue","Couleur","Sauvegarde","Raccourcis"},
	{"Activer la visée","Verrouiller la cible","Viser en maintenant (clic droit)","Ignorer les équipiers","Vérifier les murs","Partie ciblée","Tête","Corps","Centre","Afficher le cercle","Portée de visée","Fluidité de visée"},
	{"Activer la détection","Halo du corps","Nom, distance et santé","Distance max. de détection"},
	{"Activer la vitesse","Valeur de vitesse","Activer le saut","Puissance de saut","Saut infini","Activer le vol","Vitesse de vol","Traverser les murs (Noclip)","Changer la gravité","Valeur de gravité"},
	{"Éclairage total (Fullbright)","Changer le champ de vision","Champ de vision","Anti-expulsion pour inactivité","Réapparaître","Rejoindre le serveur"},
	{"Rouge","Vert","Bleu","Sauvegarde auto","Sauvegarder","Supprimer les données","Sauvegardé","Supprimé"},
	{"Développeur  •  Storm Hub V7","Masquer / afficher le menu","Vol : haut / bas","Décharger le script","RightShift = Masquer"},
	{"Fermer Storm Hub ?","Toutes les fonctions seront désactivées","Fermer","Annuler"},
	{"Initialisation","Analyse de l'environnement","Chargement des modules","Construction de l'interface","Liaison des événements","Prêt"},
	{"RightShift pour masquer ou afficher le menu","Faites glisser l'en-tête pour déplacer la fenêtre","Le bouton — réduit le menu en icône flottante","Vol : Espace monte, Ctrl descend"},
})

AddLang("de", {
	{"Zielen","Visuell","Spieler","Welt","Einstellungen","Info"},
	{"Filter","Reichweite & Glättung","Spieler-ESP","Geschwindigkeit","Sprung","Flug","Physik","Sicht & Licht","Werkzeuge","Sprache","Farbe","Daten speichern","Tastenkürzel"},
	{"Zielhilfe aktivieren","Ziel sperren","Zielen beim Halten (Rechtsklick)","Teamkollegen ignorieren","Wandprüfung","Zielteil","Kopf","Körper","Mitte","Kreis anzeigen","Zielreichweite","Zielglättung"},
	{"ESP aktivieren","Körperleuchten","Name, Distanz & Leben","Max. ESP-Distanz"},
	{"Geschwindigkeit aktivieren","Geschwindigkeitswert","Sprung aktivieren","Sprungkraft","Unendlicher Sprung","Flug aktivieren","Fluggeschwindigkeit","Durch Wände (Noclip)","Schwerkraft ändern","Schwerkraftwert"},
	{"Volle Helligkeit (Fullbright)","Sichtfeld ändern","Sichtfeld","Anti-AFK","Charakter neu starten","Server neu betreten"},
	{"Rot","Grün","Blau","Autospeichern","Jetzt speichern","Gespeicherte Daten löschen","Gespeichert","Gelöscht"},
	{"Entwickler  •  Storm Hub V7","Menü ein-/ausblenden","Flug: hoch / runter","Skript entladen","RightShift = Ausblenden"},
	{"Storm Hub schließen?","Alle Funktionen werden deaktiviert","Schließen","Abbrechen"},
	{"System wird initialisiert","Umgebung wird geprüft","Module werden geladen","Oberfläche wird erstellt","Ereignisse werden verknüpft","Bereit"},
	{"RightShift blendet das Menü ein oder aus","Ziehe die Kopfzeile, um das Fenster zu verschieben","Die Taste — wandelt das Menü in ein schwebendes Symbol um","Flug: Leertaste hoch, Strg runter"},
})

AddLang("pt", {
	{"Mira","Visuais","Jogador","Mundo","Configurações","Info"},
	{"Filtros","Alcance e suavidade","Detecção de jogadores","Velocidade","Pulo","Voo","Física","Visão e iluminação","Ferramentas","Idioma","Cor","Salvar dados","Atalhos"},
	{"Ativar mira","Travar alvo","Mirar ao segurar (botão direito)","Ignorar colegas de equipe","Verificar paredes","Parte alvo","Cabeça","Corpo","Centro","Mostrar círculo","Alcance da mira","Suavidade da mira"},
	{"Ativar detecção","Brilho do corpo","Nome, distância e vida","Distância máx. de detecção"},
	{"Ativar velocidade","Valor da velocidade","Ativar pulo","Força do pulo","Pulo infinito","Ativar voo","Velocidade de voo","Atravessar paredes (Noclip)","Alterar gravidade","Valor da gravidade"},
	{"Iluminação total (Fullbright)","Alterar campo de visão","Campo de visão","Anti-AFK","Reaparecer personagem","Reentrar no servidor"},
	{"Vermelho","Verde","Azul","Salvar automaticamente","Salvar agora","Apagar dados salvos","Salvo","Apagado"},
	{"Desenvolvedor  •  Storm Hub V7","Ocultar / mostrar menu","Voo: subir / descer","Descarregar script","RightShift = Ocultar"},
	{"Fechar o Storm Hub?","Todas as funções serão desativadas","Fechar","Cancelar"},
	{"Iniciando sistema","Verificando ambiente","Carregando módulos","Construindo interface","Vinculando eventos","Pronto"},
	{"RightShift oculta ou mostra o menu","Arraste o cabeçalho para mover a janela","O botão — transforma o menu em ícone flutuante","Voo: Espaço sobe, Ctrl desce"},
})

AddLang("ru", {
	{"Прицел","Визуал","Игрок","Мир","Настройки","Инфо"},
	{"Фильтры","Радиус и плавность","Обнаружение игроков","Скорость","Прыжок","Полёт","Физика","Обзор и освещение","Инструменты","Язык","Цвет","Сохранение данных","Горячие клавиши"},
	{"Включить прицел","Захват цели","Наведение при удержании (ПКМ)","Игнорировать союзников","Проверка стен","Часть цели","Голова","Тело","Центр","Показать круг","Радиус наведения","Плавность наведения"},
	{"Включить обнаружение","Свечение тела","Имя, дистанция и здоровье","Макс. дистанция обнаружения"},
	{"Включить скорость","Значение скорости","Включить прыжок","Сила прыжка","Бесконечный прыжок","Включить полёт","Скорость полёта","Сквозь стены (Noclip)","Изменить гравитацию","Значение гравитации"},
	{"Полная яркость (Fullbright)","Изменить поле зрения","Поле зрения","Анти-AFK","Возродить персонажа","Перезайти на сервер"},
	{"Красный","Зелёный","Синий","Автосохранение","Сохранить сейчас","Удалить сохранённые данные","Сохранено","Удалено"},
	{"Разработчик  •  Storm Hub V7","Скрыть / показать меню","Полёт: вверх / вниз","Выгрузить скрипт","RightShift = Скрыть"},
	{"Закрыть Storm Hub?","Все функции будут отключены","Закрыть","Отмена"},
	{"Инициализация системы","Проверка окружения","Загрузка модулей","Построение интерфейса","Привязка событий","Готово"},
	{"RightShift скрывает или показывает меню","Перетащите заголовок, чтобы переместить окно","Кнопка — превращает меню в плавающий значок","Полёт: Пробел вверх, Ctrl вниз"},
})

AddLang("tr", {
	{"Nişan","Görsel","Oyuncu","Dünya","Ayarlar","Bilgi"},
	{"Filtreler","Menzil ve yumuşaklık","Oyuncu algılama","Hız","Zıplama","Uçuş","Fizik","Görüş ve aydınlatma","Araçlar","Dil","Renk","Veri kaydı","Kısayollar"},
	{"Nişanı etkinleştir","Hedefi kilitle","Basılı tutunca nişan al (sağ tık)","Takım arkadaşlarını yoksay","Duvar kontrolü","Hedef bölge","Kafa","Gövde","Merkez","Daireyi göster","Nişan menzili","Nişan yumuşaklığı"},
	{"Algılamayı etkinleştir","Vücut parlaması","İsim, mesafe ve can","Maks. algılama mesafesi"},
	{"Hızı etkinleştir","Hız değeri","Zıplamayı etkinleştir","Zıplama gücü","Sonsuz zıplama","Uçuşu etkinleştir","Uçuş hızı","Duvarlardan geç (Noclip)","Yerçekimini değiştir","Yerçekimi değeri"},
	{"Tam aydınlatma (Fullbright)","Görüş açısını değiştir","Görüş açısı","AFK atılmayı engelle","Karakteri yeniden doğur","Sunucuya yeniden gir"},
	{"Kırmızı","Yeşil","Mavi","Otomatik kaydet","Şimdi kaydet","Kayıtlı verileri sil","Kaydedildi","Silindi"},
	{"Geliştirici  •  Storm Hub V7","Menüyü gizle / göster","Uçuş: yukarı / aşağı","Betiği kaldır","RightShift = Gizle"},
	{"Storm Hub kapatılsın mı?","Tüm özellikler kapatılacak","Kapat","İptal"},
	{"Sistem başlatılıyor","Ortam taranıyor","Modüller yükleniyor","Arayüz oluşturuluyor","Olaylar bağlanıyor","Hazır"},
	{"RightShift menüyü gizler veya gösterir","Pencereyi taşımak için başlığı sürükleyin","— düğmesi menüyü yüzen simgeye dönüştürür","Uçuş: Boşluk yukarı, Ctrl aşağı"},
})

AddLang("zh", {
	{"瞄准","视觉","玩家","世界","设置","信息"},
	{"过滤","范围与平滑","玩家透视","速度","跳跃","飞行","物理","视野与光照","工具","语言","颜色","保存数据","快捷键"},
	{"启用瞄准","锁定目标","按住瞄准（右键）","忽略队友","墙体检测","目标部位","头部","身体","中心","显示圆圈","瞄准范围","瞄准平滑度"},
	{"启用透视","身体发光","名称、距离和血量","最大透视距离"},
	{"启用加速","速度数值","启用跳跃","跳跃力度","无限跳跃","启用飞行","飞行速度","穿墙（Noclip）","修改重力","重力数值"},
	{"全亮（Fullbright）","修改视角","视角范围","防挂机踢出","重生角色","重新进入服务器"},
	{"红","绿","蓝","自动保存","立即保存","删除已保存数据","已保存","已删除"},
	{"开发者  •  Storm Hub V7","隐藏 / 显示菜单","飞行：上 / 下","卸载脚本","RightShift = 隐藏"},
	{"关闭 Storm Hub？","所有功能将被关闭","关闭","取消"},
	{"正在初始化系统","正在检查环境","正在加载模块","正在构建界面","正在绑定事件","就绪"},
	{"按 RightShift 隐藏或显示菜单","拖动标题栏可移动窗口","— 按钮可将菜单变为悬浮图标","飞行：空格上升，Ctrl 下降"},
})

AddLang("ja", {
	{"エイム","ビジュアル","プレイヤー","ワールド","設定","情報"},
	{"フィルター","範囲とスムーズさ","プレイヤー検出","速度","ジャンプ","飛行","物理","視界と照明","ツール","言語","カラー","データ保存","ショートカット"},
	{"エイムを有効化","ターゲットをロック","押している間エイム（右クリック）","味方を無視","壁チェック","狙う部位","頭","体","中心","円を表示","エイム範囲","エイムのなめらかさ"},
	{"検出を有効化","体の発光","名前・距離・体力","最大検出距離"},
	{"速度を有効化","速度の値","ジャンプを有効化","ジャンプ力","無限ジャンプ","飛行を有効化","飛行速度","壁抜け（Noclip）","重力を変更","重力の値"},
	{"全体を明るく（Fullbright）","視野角を変更","視野角","放置キック防止","キャラをリスポーン","サーバーに再参加"},
	{"赤","緑","青","自動保存","今すぐ保存","保存データを削除","保存しました","削除しました"},
	{"開発者  •  Storm Hub V7","メニューの表示 / 非表示","飛行：上 / 下","スクリプトを終了","RightShift = 非表示"},
	{"Storm Hub を閉じますか？","すべての機能が停止します","閉じる","キャンセル"},
	{"システムを初期化中","環境を確認中","モジュールを読み込み中","インターフェースを構築中","イベントを接続中","準備完了"},
	{"RightShift でメニューを表示 / 非表示","ヘッダーをドラッグしてウィンドウを移動","— ボタンでメニューを浮遊アイコンにします","飛行：スペースで上昇、Ctrl で下降"},
})

AddLang("ko", {
	{"조준","시각","플레이어","월드","설정","정보"},
	{"필터","범위 및 부드러움","플레이어 감지","속도","점프","비행","물리","시야 및 조명","도구","언어","색상","데이터 저장","단축키"},
	{"조준 활성화","타겟 고정","누르고 있을 때 조준 (우클릭)","팀원 무시","벽 확인","조준 부위","머리","몸통","중앙","원 표시","조준 범위","조준 부드러움"},
	{"감지 활성화","몸 발광","이름, 거리, 체력","최대 감지 거리"},
	{"속도 활성화","속도 값","점프 활성화","점프력","무한 점프","비행 활성화","비행 속도","벽 통과 (Noclip)","중력 변경","중력 값"},
	{"전체 밝기 (Fullbright)","시야각 변경","시야각","잠수 강퇴 방지","캐릭터 리스폰","서버 재접속"},
	{"빨강","초록","파랑","자동 저장","지금 저장","저장된 데이터 삭제","저장됨","삭제됨"},
	{"개발자  •  Storm Hub V7","메뉴 숨기기 / 표시","비행: 위 / 아래","스크립트 해제","RightShift = 숨기기"},
	{"Storm Hub를 닫을까요?","모든 기능이 꺼집니다","닫기","취소"},
	{"시스템 초기화 중","환경 확인 중","모듈 불러오는 중","인터페이스 구성 중","이벤트 연결 중","준비 완료"},
	{"RightShift로 메뉴를 숨기거나 표시합니다","헤더를 끌어 창을 이동하세요","— 버튼은 메뉴를 떠다니는 아이콘으로 바꿉니다","비행: 스페이스 상승, Ctrl 하강"},
})

AddLang("hi", {
	{"निशाना","दृश्य","खिलाड़ी","दुनिया","सेटिंग्स","जानकारी"},
	{"फ़िल्टर","दायरा और सहजता","खिलाड़ी पहचान","गति","कूद","उड़ान","भौतिकी","दृश्य और रोशनी","उपकरण","भाषा","रंग","डेटा सहेजें","शॉर्टकट"},
	{"निशाना सक्रिय करें","लक्ष्य लॉक करें","दबाए रखने पर निशाना (राइट क्लिक)","साथियों को अनदेखा करें","दीवार जाँच","लक्ष्य भाग","सिर","शरीर","केंद्र","घेरा दिखाएँ","निशाने का दायरा","निशाने की सहजता"},
	{"पहचान सक्रिय करें","शरीर की चमक","नाम, दूरी और स्वास्थ्य","अधिकतम पहचान दूरी"},
	{"गति सक्रिय करें","गति मान","कूद सक्रिय करें","कूद की शक्ति","अनंत कूद","उड़ान सक्रिय करें","उड़ान की गति","दीवारों के पार (Noclip)","गुरुत्वाकर्षण बदलें","गुरुत्वाकर्षण मान"},
	{"पूरी रोशनी (Fullbright)","कैमरा दृश्य-कोण बदलें","कैमरा दृश्य-कोण","निष्क्रियता से निकाले जाने से बचाव","किरदार को पुनर्जीवित करें","सर्वर में दोबारा जुड़ें"},
	{"लाल","हरा","नीला","स्वतः सहेजें","अभी सहेजें","सहेजा हुआ डेटा हटाएँ","सहेजा गया","हटाया गया"},
	{"डेवलपर  •  Storm Hub V7","मेनू छिपाएँ / दिखाएँ","उड़ान: ऊपर / नीचे","स्क्रिप्ट बंद करें","RightShift = छिपाएँ"},
	{"Storm Hub बंद करें?","सभी सुविधाएँ बंद हो जाएँगी","बंद करें","रद्द करें"},
	{"सिस्टम शुरू हो रहा है","वातावरण जाँचा जा रहा है","मॉड्यूल लोड हो रहे हैं","इंटरफ़ेस बन रहा है","इवेंट जोड़े जा रहे हैं","तैयार"},
	{"RightShift से मेनू छिपाएँ या दिखाएँ","विंडो हिलाने के लिए हेडर खींचें","— बटन मेनू को तैरते आइकन में बदल देता है","उड़ान: Space ऊपर, Ctrl नीचे"},
})

AddLang("id", {
	{"Bidik","Visual","Pemain","Dunia","Pengaturan","Info"},
	{"Filter","Jangkauan & Kehalusan","Deteksi Pemain","Kecepatan","Lompat","Terbang","Fisika","Penglihatan & Cahaya","Alat","Bahasa","Warna","Simpan Data","Pintasan"},
	{"Aktifkan Bidik","Kunci Target","Bidik Saat Ditahan (Klik Kanan)","Abaikan Rekan Tim","Cek Dinding","Bagian Target","Kepala","Badan","Tengah","Tampilkan Lingkaran","Jangkauan Bidik","Kehalusan Bidik"},
	{"Aktifkan Deteksi","Cahaya Tubuh","Nama, Jarak & Darah","Jarak Deteksi Maks."},
	{"Aktifkan Kecepatan","Nilai Kecepatan","Aktifkan Lompat","Kekuatan Lompat","Lompat Tanpa Batas","Aktifkan Terbang","Kecepatan Terbang","Tembus Dinding (Noclip)","Ubah Gravitasi","Nilai Gravitasi"},
	{"Terang Penuh (Fullbright)","Ubah Bidang Pandang","Bidang Pandang","Anti-AFK","Hidupkan Ulang Karakter","Masuk Ulang Server"},
	{"Merah","Hijau","Biru","Simpan Otomatis","Simpan Sekarang","Hapus Data Tersimpan","Tersimpan","Terhapus"},
	{"Pengembang  •  Storm Hub V7","Sembunyikan / Tampilkan Menu","Terbang: Atas / Bawah","Hentikan Skrip","RightShift = Sembunyikan"},
	{"Tutup Storm Hub?","Semua fitur akan dimatikan","Tutup","Batal"},
	{"Menyiapkan sistem","Memeriksa lingkungan","Memuat modul","Membangun antarmuka","Menghubungkan event","Siap"},
	{"RightShift untuk menyembunyikan atau menampilkan menu","Seret header untuk memindahkan jendela","Tombol — mengubah menu menjadi ikon mengambang","Terbang: Spasi naik, Ctrl turun"},
})

AddLang("it", {
	{"Mira","Visivo","Giocatore","Mondo","Impostazioni","Info"},
	{"Filtri","Raggio e fluidità","Rilevamento giocatori","Velocità","Salto","Volo","Fisica","Visione e luce","Strumenti","Lingua","Colore","Salva dati","Scorciatoie"},
	{"Attiva mira","Blocca bersaglio","Mira tenendo premuto (clic destro)","Ignora i compagni","Controllo muri","Parte bersaglio","Testa","Corpo","Centro","Mostra cerchio","Raggio di mira","Fluidità di mira"},
	{"Attiva rilevamento","Alone del corpo","Nome, distanza e salute","Distanza max. di rilevamento"},
	{"Attiva velocità","Valore velocità","Attiva salto","Forza del salto","Salto infinito","Attiva volo","Velocità di volo","Attraversa muri (Noclip)","Cambia gravità","Valore gravità"},
	{"Luce totale (Fullbright)","Cambia campo visivo","Campo visivo","Anti-AFK","Rigenera personaggio","Rientra nel server"},
	{"Rosso","Verde","Blu","Salvataggio automatico","Salva ora","Elimina dati salvati","Salvato","Eliminato"},
	{"Sviluppatore  •  Storm Hub V7","Nascondi / mostra menu","Volo: su / giù","Scarica script","RightShift = Nascondi"},
	{"Chiudere Storm Hub?","Tutte le funzioni verranno disattivate","Chiudi","Annulla"},
	{"Inizializzazione","Controllo ambiente","Caricamento moduli","Creazione interfaccia","Collegamento eventi","Pronto"},
	{"RightShift nasconde o mostra il menu","Trascina l'intestazione per spostare la finestra","Il pulsante — trasforma il menu in icona flottante","Volo: Spazio sale, Ctrl scende"},
})

local function Tr(S)
	local Idx = SrcIndex[S]
	if not Idx or CurLang == "ar" then return S end
	local T = Langs[CurLang]
	local Grp = T and T[Idx[1]]
	local R = Grp and Grp[Idx[2]]
	if not R then
		local E = Langs.en
		local EG = E and E[Idx[1]]
		R = EG and EG[Idx[2]]
	end
	return R or S
end

local Conns = {}

local function Bind(Signal, Fn)
	local C = Signal:Connect(Fn)
	table.insert(Conns, C)
	return C
end

local function New(Class, Props, Parent)
	local O = Instance.new(Class)
	for K,V in pairs(Props) do
		O[K] = V
		if K == "Text" and type(V) == "string" then
			if SrcIndex[V] then
				Localized[#Localized + 1] = {Obj = O, Key = V}
			end
		elseif TrackTheme and typeof(V) == "Color3" then
			local Kind = (V == ACCENT and 1) or (V == ACCENT_DARK and 2) or (V == ACCENT_SOFT and 3)
			if Kind then
				Themed[#Themed + 1] = {O, K, Kind}
			end
		end
	end
	if Parent then
		O.Parent = Parent
	end
	return O
end

local function Corner(O, R)
	return New("UICorner", {CornerRadius = (R == "full") and UDim.new(1,0) or UDim.new(0,R)}, O)
end

local function Stroke(O, Color, Thickness, Transparency)
	return New("UIStroke", {
		Color = Color or ACCENT,
		Thickness = Thickness or 1,
		Transparency = Transparency or 0,
	}, O)
end

local function Tween(O, Time, Props, Style, Dir)
	local T = TweenService:Create(O, TweenInfo.new(Time, Style or Enum.EasingStyle.Quad, Dir or Enum.EasingDirection.Out), Props)
	T:Play()
	return T
end

local function Pulse(Obj, A, B, Time, Alive)
	task.spawn(function()
		while Alive() do
			Tween(Obj, Time, A, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			task.wait(Time)
			Tween(Obj, Time, B, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			task.wait(Time)
		end
	end)
end

local function AddGlow(Obj)
	for _,Info in ipairs({{7,.7},{15,.88}}) do
		local S = Stroke(Obj, ACCENT, Info[1], Info[2])
		Pulse(S,
			{Transparency = Info[2] + .1, Thickness = Info[1] + 4},
			{Transparency = Info[2], Thickness = Info[1]},
			1,
			function() return Obj.Parent ~= nil end
		)
	end
end

local GradSeq = ColorSequence.new({
	ColorSequenceKeypoint.new(0, ACCENT),
	ColorSequenceKeypoint.new(.5, Color3.fromRGB(70,8,16)),
	ColorSequenceKeypoint.new(1, ACCENT),
})

local function GradStroke(Obj, Thickness, Transparency)
	local S = Stroke(Obj, ACCENT, Thickness, Transparency or 0)
	local G = New("UIGradient", {Color = GradSeq}, S)
	Themed[#Themed + 1] = {G, "Color", 4}
	return S, G
end

local function Hover(Btn, Over, Back)
	local function Get(P) return type(P) == "function" and P() or P end
	Btn.MouseEnter:Connect(function() Tween(Btn, .15, Get(Over)) end)
	Btn.MouseLeave:Connect(function() Tween(Btn, .15, Get(Back)) end)
end

--==================================================
-- THEME / LANGUAGE APPLY + SAVE SYSTEM
--==================================================

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SAVE_FILE = "StormHub_V7.json"

local function ComputeTheme(C)
	ACCENT = C
	ACCENT_DARK = C:Lerp(Color3.new(0,0,0), .57)
	ACCENT_SOFT = C:Lerp(Color3.new(1,1,1), .42)
	GradSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0, ACCENT),
		ColorSequenceKeypoint.new(.5, ACCENT_DARK:Lerp(Color3.new(0,0,0), .35)),
		ColorSequenceKeypoint.new(1, ACCENT),
	})
end

local function SetTheme(C)
	ComputeTheme(C)
	local Keep = {}
	for _,E in ipairs(Themed) do
		local O = E[1]
		if O:IsDescendantOf(game) then
			Keep[#Keep + 1] = E
			local Kind = E[3]
			if Kind == 4 then
				O.Color = GradSeq
			else
				O[E[2]] = (Kind == 1 and ACCENT) or (Kind == 2 and ACCENT_DARK) or ACCENT_SOFT
			end
		end
	end
	Themed = Keep
	for _,F in ipairs(ThemeHooks) do
		pcall(F)
	end
end

local function SetLang(Code)
	if Code ~= "ar" and not Langs[Code] then Code = "ar" end
	CurLang = Code
	local Keep = {}
	for _,E in ipairs(Localized) do
		if E.Obj:IsDescendantOf(game) then
			Keep[#Keep + 1] = E
			local T = Tr(E.Key)
			E.Obj.Text = E.Wrap and E.Wrap(T) or T
		end
	end
	Localized = Keep
	for _,F in ipairs(LangHooks) do
		pcall(F)
	end
end

local function ReadSaved()
	local Str
	if typeof(readfile) == "function" and typeof(isfile) == "function" then
		local Ok, R = pcall(function()
			if isfile(SAVE_FILE) then return readfile(SAVE_FILE) end
		end)
		if Ok and type(R) == "string" then Str = R end
	end
	if not Str then
		local Remote = ReplicatedStorage:FindFirstChild("StormHubSave")
		if not Remote and typeof(writefile) ~= "function" then
			Remote = ReplicatedStorage:WaitForChild("StormHubSave", 1.5)
		end
		if Remote then
			local Ok, R = pcall(function() return Remote:InvokeServer("Load") end)
			if Ok and type(R) == "string" then Str = R end
		end
	end
	return Str
end

local function WriteSaved(Str)
	if typeof(writefile) == "function" then
		return (pcall(writefile, SAVE_FILE, Str))
	end
	local Remote = ReplicatedStorage:FindFirstChild("StormHubSave")
	if Remote then
		local Ok, R = pcall(function() return Remote:InvokeServer("Save", Str) end)
		return Ok and R == true
	end
	return false
end

local function SaveNow()
	local Data = {
		Lang = CurLang,
		Auto = SaveState.Auto,
		Theme = {
			math.floor(ACCENT.R * 255 + .5),
			math.floor(ACCENT.G * 255 + .5),
			math.floor(ACCENT.B * 255 + .5),
		},
		Cfg = Cfg,
	}
	local Ok, Str = pcall(HttpService.JSONEncode, HttpService, Data)
	if not Ok then return false end
	Dirty = false
	return WriteSaved(Str)
end

local function DeleteSaved()
	local Ok = false
	if typeof(delfile) == "function" and typeof(isfile) == "function" then
		pcall(function()
			if isfile(SAVE_FILE) then delfile(SAVE_FILE) end
		end)
		Ok = true
	end
	local Remote = ReplicatedStorage:FindFirstChild("StormHubSave")
	if Remote then
		local S, R = pcall(function() return Remote:InvokeServer("Delete") end)
		Ok = Ok or (S and R == true)
	end
	Dirty = false
	return Ok
end

-- تحميل البيانات المحفوظة قبل بناء الواجهة
do
	local Str = ReadSaved()
	if Str then
		local Ok, Data = pcall(HttpService.JSONDecode, HttpService, Str)
		if Ok and type(Data) == "table" then
			if type(Data.Cfg) == "table" then
				for K,V in pairs(Cfg) do
					local S = Data.Cfg[K]
					if S ~= nil and typeof(S) == typeof(V) then
						Cfg[K] = S
					end
				end
			end
			if type(Data.Lang) == "string" and (Data.Lang == "ar" or Langs[Data.Lang]) then
				CurLang = Data.Lang
			end
			if type(Data.Auto) == "boolean" then
				SaveState.Auto = Data.Auto
			end
			local T = Data.Theme
			if type(T) == "table" and #T == 3 then
				local function Ch(X) return math.clamp(math.floor(tonumber(X) or 0), 0, 255) end
				ComputeTheme(Color3.fromRGB(Ch(T[1]), Ch(T[2]), Ch(T[3])))
			end
		end
	end
end

-- اختيار مكان الواجهة (gethui / CoreGui لو متاح، وإلا PlayerGui)
local GuiRoot = PlayerGui
do
	local Ok, Root = pcall(function()
		local H = (typeof(gethui) == "function" and gethui()) or game:GetService("CoreGui")
		local Test = Instance.new("Folder")
		Test.Parent = H
		Test:Destroy()
		return H
	end)
	if Ok and Root then GuiRoot = Root end
end

-- تنظيف أي نسخة قديمة
for _,R in ipairs({PlayerGui, GuiRoot}) do
	local Old = R:FindFirstChild("StormHub")
	if Old then Old:Destroy() end
end
pcall(function()
	RunService:UnbindFromRenderStep("StormHub_Aim")
end)

local Gui = New("ScreenGui", {
	Name = "StormHub",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 999,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, GuiRoot)

--==================================================
-- رموز مرسومة بالكود (بدون رفع صور)
--==================================================

-- شفرة مدببة مرسومة بشرائح (من R0 إلى R1) بدءاً من نقطة (Cx,Cy)
local function Blade(G, Cx, Cy, Ang, R0, R1, W, Pow, Col, N, Tr)
	local A = math.rad(Ang)
	local Dx, Dy = math.cos(A), math.sin(A)
	local Len = R1 - R0
	local Dr = Len / N
	for I = 1, N do
		local T = (I - .5) / N
		local R = R0 + T * Len
		local Wd = math.max(.8, W * (1 - T) ^ Pow)
		New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromOffset(Cx + Dx * R, Cy + Dy * R),
			Size = UDim2.fromOffset(Dr * 1.25 + 1, Wd),
			Rotation = Ang,
			BackgroundColor3 = Col,
			BackgroundTransparency = Tr or 0,
			BorderSizePixel = 0,
		}, G)
	end
end

local function Disc(G, X, Y, R, Fill, Edge, Th)
	local P = {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromOffset(X, Y),
		Size = UDim2.fromOffset(R * 2, R * 2),
		BorderSizePixel = 0,
	}
	if Fill then P.BackgroundColor3 = Fill else P.BackgroundTransparency = 1 end
	local F = New("Frame", P, G)
	Corner(F, "full")
	if Edge then Stroke(F, Edge, math.max(1, Th), 0) end
	return F
end

local function NewGroup(Parent, Size, Pos, GroupT, Z)
	return New("CanvasGroup", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = Pos,
		Size = UDim2.fromOffset(Size, Size),
		BackgroundTransparency = 1,
		GroupTransparency = GroupT or 0,
		ZIndex = Z or 1,
	}, Parent)
end

-- الشعار الأول: نجمة بثمانية أطراف + حلقات + صليب (الواجهة الرئيسية)
local function BuildEmblem1(Parent, Size, Detail, Pos, GroupT, Z)
	local G = NewGroup(Parent, Size, Pos, GroupT, Z)
	local C = Size / 2
	local N = (Detail == 1) and 12 or 6
	local Core = Color3.fromRGB(16,6,9)

	for I = 0, 7 do
		local Ang = -90 + I * 45
		local Big = (I % 2 == 0)
		local R1 = Size * (Big and .45 or .395)
		local W = Size * (Big and .15 or .125)
		Blade(G, C, C, Ang, Size * .17, R1, W, 1.15, ACCENT_DARK, N)
		Blade(G, C, C, Ang, Size * .17, R1 - Size * .012, W * .78, 1.15, ACCENT, N)
		if Detail == 1 then
			Blade(G, C, C, Ang, Size * .19, R1 - Size * .05, W * .4, 1.15, Core, N)
		end
	end

	Disc(G, C, C, Size * .2, Core, ACCENT, Size * .022)
	Disc(G, C, C, Size * .15, Core, ACCENT, Size * .014)

	if Detail == 1 then
		for _,Ang in ipairs({0, 90, 180, 270}) do
			local A = math.rad(Ang)
			Blade(G, C, C, Ang, Size * .025, Size * .125, Size * .03, .8, ACCENT, 5)
			Disc(G, C + math.cos(A) * Size * .2, C + math.sin(A) * Size * .2, Size * .04, ACCENT_DARK, ACCENT, Size * .01)
		end
		Disc(G, C, C, Size * .03, Core, ACCENT, Size * .01)
	end

	return G
end

-- الشعار الثاني: نجمة حمراء بأربع رماح + أربع شفرات بيضاء متوهجة (زر الاختصار)
local function BuildEmblem2(Parent, Size, Pos, GroupT, Z)
	local G = NewGroup(Parent, Size, Pos, GroupT, Z)
	local C = Size / 2
	local White = Color3.new(1,1,1)

	for _,D in ipairs({-135, -45, 45, 135}) do
		local A = math.rad(D)
		local Cx, Cy = C + math.cos(A) * Size * .30, C + math.sin(A) * Size * .30
		for _,Sp in ipairs({{D + 90, .2}, {D, .13}}) do
			for _,Flip in ipairs({0, 180}) do
				Blade(G, Cx, Cy, Sp[1] + Flip, 0, Size * Sp[2], Size * .075, 1.4, White, 8, .8)
				Blade(G, Cx, Cy, Sp[1] + Flip, 0, Size * Sp[2], Size * .032, 1.4, White, 8, 0)
			end
		end
	end

	for I = 0, 3 do
		Blade(G, C, C, -90 + I * 90, Size * .08, Size * .47, Size * .075, 2, ACCENT, 16)
	end

	for _,D in ipairs({-135, -45, 45, 135}) do
		Blade(G, C, C, D - 8, Size * .09, Size * .27, Size * .03, 1.2, ACCENT, 8)
		Blade(G, C, C, D + 8, Size * .09, Size * .27, Size * .03, 1.2, ACCENT, 8)
	end

	Disc(G, C, C, Size * .115, Color3.new(0,0,0), ACCENT, Size * .014)

	return G
end

-- الشعار الثالث: جمجمة مهرّج حمراء مخيفة (زر الاختصار العائم)
local function BuildJesterSkull(Parent, Size, Pos, GroupT, Z)
	local G = NewGroup(Parent, Size, Pos, GroupT, Z)
	local Core = Color3.fromRGB(8,2,3)
	local HatX, HatY = Size * .5, Size * .40

	-- قبعة المهرّج: ثلاث أطراف مدببة من نفس القاعدة + كرة بنهاية كل طرف
	local function HatPoint(Ang, Len)
		Blade(G, HatX, HatY, Ang, Size * .02, Len, Size * .155, 1.25, ACCENT, 10)
		local R = math.rad(Ang)
		Disc(G, HatX + math.cos(R) * Len, HatY + math.sin(R) * Len, Size * .05, ACCENT, ACCENT_SOFT, Size * .012)
	end
	HatPoint(-90, Size * .47)
	HatPoint(-141, Size * .40)
	HatPoint(-39, Size * .40)

	-- عصابة القبعة + زر منتصفها
	Blade(G, HatX - Size * .2, HatY + Size * .025, 0, 0, Size * .4, Size * .05, .5, ACCENT_DARK, 6)
	Disc(G, HatX, HatY + Size * .025, Size * .035, Core, ACCENT, Size * .01)

	-- الجمجمة: الجبهة ثم الفك
	Disc(G, Size * .5, Size * .60, Size * .235, ACCENT, Core, Size * .016)
	Disc(G, Size * .5, Size * .745, Size * .165, ACCENT, Core, Size * .013)

	-- تجاويف العينين
	Disc(G, Size * .405, Size * .565, Size * .058, Core)
	Disc(G, Size * .595, Size * .565, Size * .058, Core)

	-- التجويف الأنفي
	Blade(G, Size * .5, Size * .595, 90, 0, Size * .065, Size * .04, 1.2, Core, 6)

	-- خط الفك / الأسنان
	for I = -2, 2 do
		New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromOffset(Size * .5 + I * Size * .034, Size * .80),
			Size = UDim2.fromOffset(Size * .016, Size * .05),
			BackgroundColor3 = Core,
			BorderSizePixel = 0,
		}, G)
	end

	return G
end

-- نجمة ☆ مرسومة بالكود ومتمركزة تماماً (تدور حول مركزها بدون انحراف)
local function BuildStar(Parent, Size, Thick)
	local F = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromScale(.5,.5),
		Size = UDim2.fromOffset(Size, Size),
		BackgroundTransparency = 1,
		ZIndex = 7,
	}, Parent)

	local C = Size / 2
	local Ro = Size * .46
	local Ri = Ro * .382
	local P = {}
	for I = 0, 9 do
		local A = math.rad(-90 + I * 36)
		local R = (I % 2 == 0) and Ro or Ri
		P[I + 1] = Vector2.new(C + math.cos(A) * R, C + math.sin(A) * R)
	end

	for I = 1, 10 do
		local A, B = P[I], P[I % 10 + 1]
		local D = B - A
		local Seg = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromOffset((A.X + B.X) / 2, (A.Y + B.Y) / 2),
			Size = UDim2.fromOffset(D.Magnitude, Thick),
			Rotation = math.deg(math.atan2(D.Y, D.X)),
			BackgroundColor3 = ACCENT,
			BorderSizePixel = 0,
			ZIndex = 7,
		}, F)
		Stroke(Seg, ACCENT, 3, .65)

		local Dot = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromOffset(A.X, A.Y),
			Size = UDim2.fromOffset(Thick, Thick),
			BackgroundColor3 = ACCENT,
			BorderSizePixel = 0,
			ZIndex = 7,
		}, F)
		Corner(Dot, "full")
	end

	return F
end

--==================================================
-- شاشة التحميل (ختم العاصفة)
--==================================================

do
	local Running = true
	local V0 = Camera.ViewportSize
	local T0 = os.clock()
	local CODE = Enum.Font.Code
	local WHITE = Color3.new(1,1,1)
	local BLACK = Color3.new(0,0,0)

	-- الصوت المميز: طنين إقلاع يبدأ فوراً + موجة طاقة قصيرة
	local BootHum = PlaySFX("Hum", .22, .95, true)
	PlaySFX("Surge", .55, 1)

	-- مقياس المشهد + موضع مركز الختم بالنسبة لمنتصف الشاشة
	local S0 = math.clamp(math.min(V0.X / 480, V0.Y / 640), .45, 1.3)
	local SigOffY = -50 * S0

	--==================================================
	-- الخلفية
	--==================================================
	local Loading = New("Frame", {
		Name = "Loading",
		Size = UDim2.fromScale(1,1),
		BackgroundColor3 = Color3.fromRGB(4,1,3),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 1,
	}, Gui)
	New("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(1,0,1)),
			ColorSequenceKeypoint.new(.55, Color3.fromRGB(14,2,7)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(34,3,11)),
		}),
		Rotation = 90,
	}, Loading)

	-- توهج الأفق من الأسفل
	local Horizon = New("Frame", {
		AnchorPoint = Vector2.new(0,1),
		Position = UDim2.fromScale(0,1),
		Size = UDim2.fromScale(1,.55),
		BackgroundColor3 = ACCENT_DARK,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, Loading)
	New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(.7, .82),
			NumberSequenceKeypoint.new(1, .45),
		}),
		Rotation = 90,
	}, Horizon)

	-- نقطة مركز التوهج والأشعة (مطابقة لمركز الختم)
	local CorePos = UDim2.new(.5, 0, .5, SigOffY)

	-- توهج مركزي ناعم
	local GlowRoot = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = CorePos,
		Size = UDim2.fromOffset(0,0),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, Loading)
	local GlowScale = New("UIScale", {Scale = S0}, GlowRoot)
	for I = 1, 14 do
		local R = 330 - I * 18
		local C = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Size = UDim2.fromOffset(R * 2, R * 2),
			BackgroundColor3 = ACCENT,
			BackgroundTransparency = .992 - I * .0045,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, GlowRoot)
		Corner(C, "full")
	end

	-- أشعة ضوء كبيرة تدور ببطء (حجمية)
	local Rays = New("CanvasGroup", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = CorePos,
		Size = UDim2.fromOffset(1200, 1200),
		BackgroundTransparency = 1,
		GroupTransparency = .88,
		ZIndex = 3,
	}, Loading)
	New("UIScale", {Scale = math.max(S0, math.max(V0.X, V0.Y) / 1500)}, Rays)
	for I = 1, 16 do
		local Ang = (I - 1) * (360 / 16) + math.random() * 6
		local A = math.rad(Ang)
		local L = 420 + math.random() * 170
		local W = 34 + math.random() * 46
		for Layer = 1, 2 do
			local Wd = (Layer == 1) and W or W * .22
			local Ray = New("Frame", {
				AnchorPoint = Vector2.new(.5,.5),
				Position = UDim2.fromOffset(600 + math.cos(A) * (L / 2 + 40), 600 + math.sin(A) * (L / 2 + 40)),
				Size = UDim2.fromOffset(L, Wd),
				Rotation = Ang,
				BackgroundColor3 = (Layer == 1) and ACCENT or ACCENT_SOFT,
				BorderSizePixel = 0,
			}, Rays)
			New("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, .1),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}, Ray)
			Corner(Ray, "full")
		end
	end

	-- دوائر بوكيه ضبابية تطفو
	for _ = 1, 11 do
		local Sz = math.random(26, 90)
		local F = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromScale(math.random(), math.random()),
			Size = UDim2.fromOffset(Sz, Sz),
			BackgroundColor3 = (math.random() < .3) and ACCENT_SOFT or ACCENT,
			BackgroundTransparency = .94 + math.random() * .04,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, Loading)
		Corner(F, "full")
		task.spawn(function()
			while Running do
				local T = math.random(60, 110) / 10
				Tween(F, T, {Position = UDim2.fromScale(math.random(), math.random())}, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
				task.wait(T)
			end
		end)
	end

	-- هالة سوداء على الأطراف (فينييت)
	local function Vig(AX, AY, W, H, Rot)
		local F = New("Frame", {
			AnchorPoint = Vector2.new(AX, AY),
			Position = UDim2.fromScale(AX, AY),
			Size = UDim2.fromScale(W, H),
			BackgroundColor3 = BLACK,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, Loading)
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, .05),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = Rot,
		}, F)
	end
	Vig(0, 0, 1, .26, 90)
	Vig(0, 1, 1, .26, -90)
	Vig(0, 0, .18, 1, 0)
	Vig(1, 0, .18, 1, 180)

	-- شرارات تصعد بحركة متموجة
	local Parts = {}
	local function SpawnEmber()
		if #Parts > 70 then return end
		local S = math.random(2, 4)
		local F = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Size = UDim2.fromOffset(S, S),
			BackgroundColor3 = (math.random() < .3) and ACCENT_SOFT or ACCENT,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, Loading)
		Corner(F, "full")
		Stroke(F, ACCENT, 4, .6)
		Parts[#Parts + 1] = {
			F = F, X = math.random() * V0.X, Y = V0.Y + 10,
			Sp = math.random(30, 90), Amp = math.random(8, 26),
			Fq = math.random(8, 20) / 10, Ph = math.random() * 6.28,
			Life = 0, Max = math.random(50, 90) / 10,
		}
	end

	--==================================================
	-- الإطار الزخرفي + نصوص الزوايا
	--==================================================
	local function Rule(AY, Off)
		local L = New("Frame", {
			AnchorPoint = Vector2.new(.5, 0),
			Position = UDim2.new(.5, 0, AY, Off),
			Size = UDim2.new(0, 0, 0, 1),
			BackgroundColor3 = ACCENT,
			BorderSizePixel = 0,
			ZIndex = 9,
		}, Loading)
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(.5, .1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}, L)
		Tween(L, 1.6, {Size = UDim2.new(.9, 0, 0, 1)}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		local D = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.new(.5, 0, AY, Off),
			Size = UDim2.fromOffset(7, 7),
			Rotation = 45,
			BackgroundColor3 = ACCENT,
			BorderSizePixel = 0,
			ZIndex = 9,
		}, Loading)
		Stroke(D, ACCENT, 5, .6)
	end
	Rule(0, 22)
	Rule(1, -22)

	New("TextLabel", {
		Position = UDim2.fromOffset(26, 34),
		Size = UDim2.fromOffset(220, 14),
		BackgroundTransparency = 1,
		Text = "STORM HUB  •  V7",
		TextColor3 = MUTED,
		TextTransparency = .2,
		TextSize = 10,
		Font = CODE,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 9,
	}, Loading)
	New("TextLabel", {
		AnchorPoint = Vector2.new(1,0),
		Position = UDim2.new(1, -26, 0, 34),
		Size = UDim2.fromOffset(220, 14),
		BackgroundTransparency = 1,
		Text = "SJJ_ATRpzx",
		TextColor3 = ACCENT_SOFT,
		TextTransparency = .15,
		TextSize = 10,
		Font = CODE,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 9,
	}, Loading)
	local Tip = New("TextLabel", {
		AnchorPoint = Vector2.new(.5,1),
		Position = UDim2.new(.5, 0, 1, -34),
		Size = UDim2.new(.9, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = MUTED,
		TextTransparency = .3,
		TextSize = 11,
		Font = FONT,
		ZIndex = 9,
	}, Loading)

	--==================================================
	-- البرق
	--==================================================
	local BoltLayer = New("Frame", {
		Size = UDim2.fromScale(1,1),
		BackgroundTransparency = 1,
		ZIndex = 6,
	}, Loading)

	local Flash = New("Frame", {
		Size = UDim2.fromScale(1,1),
		BackgroundColor3 = ACCENT_SOFT,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 8,
	}, Loading)

	local function ALine(X1, Y1, X2, Y2, Th, Color)
		local DX, DY = X2 - X1, Y2 - Y1
		return New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromOffset((X1 + X2) / 2, (Y1 + Y2) / 2),
			Size = UDim2.fromOffset(math.sqrt(DX * DX + DY * DY) + Th * .5, Th),
			Rotation = math.deg(math.atan2(DY, DX)),
			BackgroundColor3 = Color,
			BorderSizePixel = 0,
			ZIndex = 6,
		}, BoltLayer)
	end

	local Bursting = false
	local RaysPulse = 0

	-- توليد مسار برق طبيعي بطريقة "إزاحة نقطة المنتصف" (Midpoint Displacement)
	local function LightningPath(X1, Y1, X2, Y2, Depth, Disp)
		local Pts = {{X1, Y1}, {X2, Y2}}
		for _ = 1, Depth do
			local Next = {Pts[1]}
			for I = 1, #Pts - 1 do
				local A, B = Pts[I], Pts[I + 1]
				local MX, MY = (A[1] + B[1]) / 2, (A[2] + B[2]) / 2
				local DX, DY = B[1] - A[1], B[2] - A[2]
				local Len = math.sqrt(DX * DX + DY * DY)
				if Len > .001 then
					local NX, NY = -DY / Len, DX / Len
					local Off = (math.random() - .5) * 2 * Disp
					MX += NX * Off
					MY += NY * Off
				end
				Next[#Next + 1] = {MX, MY}
				Next[#Next + 1] = B
			end
			Pts = Next
			Disp *= .52
		end
		return Pts
	end

	local function DrawBolt(Pts, Th0, ThEnd, Core, Glow)
		local Made = {}
		for I = 1, #Pts - 1 do
			local T = (I - 1) / math.max(1, #Pts - 2)
			local Th = Th0 + (ThEnd - Th0) * T
			local F = ALine(Pts[I][1], Pts[I][2], Pts[I + 1][1], Pts[I + 1][2], Th, Core)
			local S = Stroke(F, Glow, Th * 3.2, .35)
			Made[#Made + 1] = {F, S}
		end
		for _,P in ipairs(Made) do
			Tween(P[1], .5, {BackgroundTransparency = 1})
			Tween(P[2], .5, {Transparency = 1, Thickness = .4})
			Debris:AddItem(P[1], .55)
		end
	end

	local function Bolt(Big)
		local SX = V0.X * (.22 + math.random() * .56)
		local EX = SX + (math.random() - .5) * 90
		local EY = V0.Y * (Big and .52 or (.3 + math.random() * .2))

		local Main = LightningPath(SX, -14, EX, EY, Big and 5 or 4, Big and 46 or 30)
		DrawBolt(Main, Big and 3.4 or 2.2, Big and 1 or .6, WHITE, ACCENT)

		-- فروع جانبية تنطلق من نقاط على المسار الرئيسي، بنفس أسلوب الإزاحة
		local BranchN = Big and 3 or 1
		for _ = 1, BranchN do
			local K = math.random(math.floor(#Main * .25), math.floor(#Main * .7))
			local Origin = Main[K]
			local Ang = math.rad(55 + math.random() * 50) * (math.random() < .5 and 1 or -1)
			local Len = (Big and 110 or 70) + math.random() * 50
			local BX = Origin[1] + math.sin(Ang) * Len
			local BY = Origin[2] + math.cos(Ang) * Len
			local Branch = LightningPath(Origin[1], Origin[2], BX, BY, 3, Len * .22)
			DrawBolt(Branch, Big and 1.8 or 1.2, .5, WHITE, ACCENT_SOFT)
		end

		Flash.BackgroundTransparency = Big and .62 or .87
		Tween(Flash, Big and .7 or .45, {BackgroundTransparency = 1})
		RaysPulse = Big and 1 or .5

		if Big then
			PlaySFX("Surge", .7, .92)
			PlaySFX("Zap", .9, 1.05)
		else
			PlaySFX("Zap", .4, .95 + math.random() * .2)
		end
	end

	--==================================================
	-- المركز والختم
	--==================================================
	local Center = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromScale(.5,.5),
		Size = UDim2.fromOffset(440, 610),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, Loading)
	New("UIScale", {Scale = S0}, Center)

	local function Shake()
		task.spawn(function()
			for _ = 1, 5 do
				Center.Position = UDim2.new(.5, math.random(-4, 4), .5, math.random(-3, 3))
				task.wait(.03)
			end
			Center.Position = UDim2.fromScale(.5, .5)
		end)
	end

	local SigRoot = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromOffset(220, 255),
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, Center)
	local SigScale = New("UIScale", {Scale = .01}, SigRoot)
	Tween(SigScale, 1.6, {Scale = 1}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	local function Group(Size)
		return New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Size = UDim2.fromOffset(Size, Size),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, SigRoot)
	end

	local function RLine(Parent, X1, Y1, X2, Y2, Th, Color, Trans)
		local DX, DY = X2 - X1, Y2 - Y1
		return New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.new(.5, (X1 + X2) / 2, .5, (Y1 + Y2) / 2),
			Size = UDim2.fromOffset(math.sqrt(DX * DX + DY * DY) + Th * .5, Th),
			Rotation = math.deg(math.atan2(DY, DX)),
			BackgroundColor3 = Color,
			BackgroundTransparency = Trans or 0,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, Parent)
	end

	local function Ring(Parent, R, Th, Color, Trans)
		local F = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromScale(.5,.5),
			Size = UDim2.fromOffset(R * 2, R * 2),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, Parent)
		Corner(F, "full")
		local S = Stroke(F, Color, Th, Trans)
		return F, S
	end

	local function Dot(Parent, X, Y, Sz, Color, Glow)
		local F = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.new(.5, X, .5, Y),
			Size = UDim2.fromOffset(Sz, Sz),
			BackgroundColor3 = Color,
			BorderSizePixel = 0,
			ZIndex = 6,
		}, Parent)
		Corner(F, "full")
		if Glow then Stroke(F, ACCENT, Glow, .5) end
		return F
	end

	-- حلقة التقدم (120 علامة ثابتة)
	local TickN = 120
	local TickGroup = Group(340)
	Ring(TickGroup, 168, 1.2, ACCENT, .55)
	local Ticks = {}
	for I = 1, TickN do
		local A = math.rad(-90 + (I - 1) * (360 / TickN))
		local Big = (I - 1) % 10 == 0
		local F = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.new(.5, math.cos(A) * 158, .5, math.sin(A) * 158),
			Size = UDim2.fromOffset(Big and 2 or 1.4, Big and 11 or 7),
			Rotation = math.deg(A) + 90,
			BackgroundColor3 = ACCENT_DARK,
			BackgroundTransparency = .4,
			BorderSizePixel = 0,
			ZIndex = 6,
		}, TickGroup)
		Ticks[I] = F
	end

	-- أربع إبر رئيسية خارج الحلقة
	local function Needle(Angle)
		local Ca, Sa = math.cos(Angle), math.sin(Angle)
		local R0, R1, Steps = 176, 218, 9
		local Step = (R1 - R0) / Steps
		for I = 0, Steps - 1 do
			local T = I / Steps
			local D = R0 + (I + .5) * Step
			New("Frame", {
				AnchorPoint = Vector2.new(.5,.5),
				Position = UDim2.new(.5, Ca * D, .5, Sa * D),
				Size = UDim2.fromOffset(Step * 1.4, math.max(.8, 7 * (1 - T) ^ 1.6)),
				Rotation = math.deg(Angle),
				BackgroundColor3 = ACCENT,
				BorderSizePixel = 0,
				ZIndex = 6,
			}, TickGroup)
		end
	end
	for K = 0, 3 do Needle(math.rad(-90 + K * 90)) end

	-- حلقة الأرقام الرومانية (تدور)
	local NumGroup = Group(320)
	Ring(NumGroup, 150, .8, ACCENT, .7)
	Ring(NumGroup, 124, 1.2, ACCENT, .5)
	local RomanNums = {"I","II","III","IV","V","VI","VII","VIII","IX","X","XI","XII"}
	local NumLabels = {}
	for I = 1, 12 do
		local A = math.rad(-90 + (I - 1) * 30)
		local L = New("TextLabel", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.new(.5, math.cos(A) * 137, .5, math.sin(A) * 137),
			Size = UDim2.fromOffset(26, 14),
			Rotation = math.deg(A) + 90,
			BackgroundTransparency = 1,
			Text = RomanNums[I],
			TextColor3 = ACCENT_SOFT,
			TextTransparency = .62,
			TextSize = 10,
			Font = FONT,
			ZIndex = 6,
		}, NumGroup)
		NumLabels[I] = L
	end
	Dot(NumGroup, 124, 0, 6, WHITE, 8)

	-- النجمة الثمانية {8/3} (تدور عكسياً)
	local OctGroup = Group(260)
	Ring(OctGroup, 118, .8, ACCENT, .6)
	local Verts = {}
	for I = 0, 7 do
		local A = math.rad(-90 + I * 45)
		Verts[I] = {math.cos(A) * 118, math.sin(A) * 118}
	end
	for I = 0, 7 do
		local A, B = Verts[I], Verts[(I + 3) % 8]
		RLine(OctGroup, A[1], A[2], B[1], B[2], 1.2, ACCENT, .35)
	end
	for I = 0, 7 do
		local D = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.new(.5, Verts[I][1], .5, Verts[I][2]),
			Size = UDim2.fromOffset(7, 7),
			Rotation = 45,
			BackgroundColor3 = (I % 2 == 0) and ACCENT_SOFT or ACCENT,
			BorderSizePixel = 0,
			ZIndex = 6,
		}, OctGroup)
		Stroke(D, ACCENT, 5, .6)
	end

	-- الحلقة الداخلية بأسنان
	local InGroup = Group(200)
	Ring(InGroup, 84, 2, ACCENT, .2)
	Ring(InGroup, 74, .8, ACCENT, .6)
	for I = 0, 11 do
		local A = math.rad(I * 30)
		RLine(InGroup, math.cos(A) * 86, math.sin(A) * 86, math.cos(A) * 97, math.sin(A) * 97, 2.4, ACCENT, 0)
	end

	-- القلب: كرة سوداء تحمل النسبة
	local OrbGroup = Group(110)
	local OrbScale = New("UIScale", {Scale = 1}, OrbGroup)
	for I = 1, 5 do
		local G = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromScale(.5,.5),
			Size = UDim2.fromOffset(110 + I * 16, 110 + I * 16),
			BackgroundColor3 = ACCENT,
			BackgroundTransparency = .9 + I * .018,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, OrbGroup)
		Corner(G, "full")
	end
	local Orb = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromScale(.5,.5),
		Size = UDim2.fromOffset(104, 104),
		BackgroundColor3 = Color3.fromRGB(6,1,3),
		BorderSizePixel = 0,
		ZIndex = 7,
	}, OrbGroup)
	Corner(Orb, "full")
	Stroke(Orb, ACCENT, 2, 0)
	Stroke(Orb, ACCENT, 9, .8)
	Ring(Orb, 44, .8, ACCENT, .65)
	Pulse(OrbScale, {Scale = 1.05}, {Scale = .97}, .8, function() return Running end)

	local Pct = New("TextLabel", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromScale(.5,.5),
		Size = UDim2.fromOffset(100, 40),
		BackgroundTransparency = 1,
		Text = "0%",
		TextColor3 = TEXT,
		TextSize = 30,
		Font = FONT_BLACK,
		TextStrokeColor3 = ACCENT,
		TextStrokeTransparency = .65,
		ZIndex = 8,
	}, Orb)

	-- نجمة مذنّبة تسبق التقدم
	local Beads = {}
	for I = 1, 9 do
		local Sz = math.max(2, 10 - I)
		local B = New("Frame", {
			AnchorPoint = Vector2.new(.5,.5),
			Size = UDim2.fromOffset(Sz, Sz),
			BackgroundColor3 = (I == 1) and WHITE or ACCENT_SOFT,
			BackgroundTransparency = (I - 1) * .1,
			BorderSizePixel = 0,
			ZIndex = 9,
		}, SigRoot)
		Corner(B, "full")
		if I == 1 then
			Stroke(B, ACCENT, 9, .45)
			Stroke(B, WHITE, 3, .6)
		end
		Beads[I] = B
	end

	--==================================================
	-- العنوان
	--==================================================
	local TitleHolder = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromOffset(220, 520),
		Size = UDim2.fromOffset(440, 54),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, Center)
	local TLayout = New("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 44),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, TitleHolder)
	pcall(function()
		Tween(TLayout, 2, {Padding = UDim.new(0, 10)}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	end)

	local Letters = {}
	local Word = "STORM HUB"
	for I = 1, #Word do
		local Ch = Word:sub(I,I)
		if Ch == " " then
			New("Frame", {LayoutOrder = I, Size = UDim2.fromOffset(18, 44), BackgroundTransparency = 1}, TitleHolder)
		else
			local L = New("TextLabel", {
				LayoutOrder = I,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 50),
				BackgroundTransparency = 1,
				Text = Ch,
				TextColor3 = WHITE,
				TextSize = 46,
				Font = FONT_BLACK,
				TextTransparency = 1,
				TextStrokeColor3 = ACCENT,
				TextStrokeTransparency = 1,
				ZIndex = 5,
			}, TitleHolder)
			New("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, WHITE),
					ColorSequenceKeypoint.new(.45, ACCENT_SOFT),
					ColorSequenceKeypoint.new(1, ACCENT),
				}),
				Rotation = 90,
			}, L)
			local Sc = New("UIScale", {Scale = 1}, L)
			Letters[#Letters + 1] = {L = L, S = Sc}
			task.delay(.6 + .09 * I, function()
				Tween(L, .6, {TextTransparency = 0, TextStrokeTransparency = .6})
			end)
		end
	end

	-- خط فاصل ومعيّن
	local function TRule(Left)
		local L = New("Frame", {
			AnchorPoint = Vector2.new(Left and 1 or 0, .5),
			Position = UDim2.fromOffset(Left and 208 or 232, 556),
			Size = UDim2.fromOffset(0, 1),
			BackgroundColor3 = ACCENT,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, Center)
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, Left and 1 or 0),
				NumberSequenceKeypoint.new(1, Left and 0 or 1),
			}),
		}, L)
		Tween(L, 1.6, {Size = UDim2.fromOffset(160, 1)}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	end
	TRule(true)
	TRule(false)
	local TD = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromOffset(220, 556),
		Size = UDim2.fromOffset(8, 8),
		Rotation = 45,
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, Center)
	Stroke(TD, ACCENT, 5, .6)
	Pulse(TD, {BackgroundTransparency = .5}, {BackgroundTransparency = 0}, .8, function() return Running end)

	local Status = New("TextLabel", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromOffset(220, 582),
		Size = UDim2.fromOffset(420, 18),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = ACCENT_SOFT,
		TextSize = 12,
		Font = FONT,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	}, Center)

	--==================================================
	-- التحديث كل فريم
	--==================================================
	local Shown, Target = 0, 0
	local LitTicks, LitNums = 0, 0

	local function SetTicks(Count)
		if Count <= LitTicks then return end
		for I = LitTicks + 1, Count do
			Tween(Ticks[I], .2, {BackgroundColor3 = ACCENT, BackgroundTransparency = 0})
		end
		if LitTicks > 0 then
			Tween(Ticks[LitTicks], .2, {BackgroundColor3 = ACCENT, Size = UDim2.fromOffset((LitTicks - 1) % 10 == 0 and 2 or 1.4, (LitTicks - 1) % 10 == 0 and 11 or 7)})
		end
		if Count < TickN then
			Tween(Ticks[Count], .2, {BackgroundColor3 = WHITE, Size = UDim2.fromOffset(3, 18)})
		end
		LitTicks = Count
	end

	local function SetNums(Count)
		if Count <= LitNums then return end
		for I = LitNums + 1, Count do
			Tween(NumLabels[I], .35, {TextTransparency = 0, TextColor3 = WHITE})
		end
		LitNums = Count
	end

	local Spin = RunService.RenderStepped:Connect(function(dt)
		local Now = os.clock() - T0

		Shown = Shown + (Target - Shown) * math.min(1, dt * 3)
		Pct.Text = math.floor(Shown + .5) .. "%"
		SetTicks(math.floor(Shown / 100 * TickN + .5))
		SetNums(math.floor(Shown / 100 * 12 + .001))

		NumGroup.Rotation = (NumGroup.Rotation + dt * 9) % 360
		OctGroup.Rotation = (OctGroup.Rotation - dt * 14) % 360
		InGroup.Rotation = (InGroup.Rotation + dt * 26) % 360
		Rays.Rotation = (Rays.Rotation + dt * 2.2) % 360

		RaysPulse = math.max(0, RaysPulse - dt * 1.4)
		Rays.GroupTransparency = .88 - .06 * math.sin(Now * 1.3) - RaysPulse * .3
		if Bursting then
			Rays.GroupTransparency = math.max(.45, Rays.GroupTransparency - dt)
		end

		local Head = -90 + Shown / 100 * 360
		for I,B in ipairs(Beads) do
			local A = math.rad(Head - (I - 1) * 2.4)
			B.Position = UDim2.fromOffset(math.cos(A) * 168, math.sin(A) * 168)
		end

		for I = #Parts, 1, -1 do
			local P = Parts[I]
			P.Life += dt
			P.Y -= P.Sp * dt
			local T = P.Life / P.Max
			if T >= 1 or P.Y < -10 then
				P.F:Destroy()
				table.remove(Parts, I)
			else
				P.F.Position = UDim2.fromOffset(P.X + math.sin(Now * P.Fq + P.Ph) * P.Amp, P.Y)
				P.F.BackgroundTransparency = 1 - math.min(T / .12, 1) * (1 - T) * .9
			end
		end
	end)

	task.spawn(function()
		while Running do
			SpawnEmber()
			task.wait(.07)
		end
	end)

	-- برق عشوائي هادئ في الخلفية
	task.spawn(function()
		task.wait(2.5)
		while Running and not Bursting do
			task.wait(math.random(32, 55) / 10)
			if Running and not Bursting then Bolt(false) end
		end
	end)

	-- موجة تلمع على حروف العنوان
	task.spawn(function()
		task.wait(2.6)
		while Running do
			for I,Info in ipairs(Letters) do
				task.delay(.08 * I, function()
					if not Running then return end
					Tween(Info.S, .22, {Scale = 1.16})
					Tween(Info.L, .22, {TextStrokeTransparency = .15})
					task.wait(.24)
					if not Running then return end
					Tween(Info.S, .4, {Scale = 1})
					Tween(Info.L, .4, {TextStrokeTransparency = .6})
				end)
			end
			task.wait(4)
		end
	end)

	local Roman = {"I","II","III","IV","V","VI"}

	local Tips = {
		"RightShift لإخفاء وإظهار الواجهة",
		"اسحب الهيدر لتحريك النافذة",
		"زر — يحوّل الواجهة إلى أيقونة عائمة",
		"الطيران: Space للأعلى و Ctrl للأسفل",
	}

	local Stages = {
		{"تهيئة النظام", 14},
		{"فحص البيئة", 30},
		{"تحميل الوحدات", 52},
		{"بناء الواجهة", 74},
		{"ربط الأحداث", 91},
		{"جاهز", 100},
	}

	task.wait(1.4)
	Bolt(false)

	for I,S in ipairs(Stages) do
		Status.Text = Roman[I] .. " / VI   •   " .. Tr(S[1])
		Status.TextTransparency = 1
		Tween(Status, .3, {TextTransparency = 0})
		Tip.Text = Tr(Tips[(I - 1) % #Tips + 1])
		Target = S[2]
		if I > 1 then
			Bolt(false)
			Shake()
		end
		task.wait(math.random(65, 95) / 100)
	end

	task.wait(.7)

	--==================================================
	-- الذروة: برق عظيم + موجات + انفجار الختم
	--==================================================
	Bursting = true
	if BootHum then Tween(BootHum, .4, {Volume = 0}) end
	PlaySFX("Surge", .9, .8)
	Bolt(true)
	task.delay(.12, function() Bolt(true) end)
	Shake()

	for I = 1, 3 do
		task.delay((I - 1) * .13, function()
			local R = New("Frame", {
				AnchorPoint = Vector2.new(.5,.5),
				Size = UDim2.fromOffset(340, 340),
				BackgroundTransparency = 1,
				ZIndex = 7,
			}, SigRoot)
			Corner(R, "full")
			local St = Stroke(R, ACCENT_SOFT, 5, .05)
			local Big = 340 + I * 520
			Tween(R, .8, {Size = UDim2.fromOffset(Big, Big)}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
			Tween(St, .8, {Transparency = 1, Thickness = .5})
			Debris:AddItem(R, .9)
		end)
	end

	for _,Info in ipairs(Letters) do
		Tween(Info.L, .3, {TextStrokeTransparency = 0})
		Tween(Info.S, .3, {Scale = 1.2})
	end

	Tween(SigScale, .35, {Scale = 1.12}, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	task.wait(.55)
	Tween(SigScale, .6, {Scale = 3.4}, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	for _,Info in ipairs(Letters) do
		Tween(Info.L, .5, {TextTransparency = 1, TextStrokeTransparency = 1})
	end

	local Fade = New("Frame", {
		Size = UDim2.fromScale(1,1),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 200,
	}, Gui)
	task.wait(.25)
	Tween(Fade, .45, {BackgroundTransparency = 0})
	task.wait(.5)

	Running = false
	Spin:Disconnect()
	Loading:Destroy()
	if BootHum then pcall(function() BootHum:Stop() BootHum:Destroy() end) end

	Tween(Fade, .6, {BackgroundTransparency = 1})
	Debris:AddItem(Fade, .7)
end

TrackTheme = true

-- الواجهة الرئيسية داخل دالة مستقلة (لتجنب حد 200 متغير محلي)
local function BuildMainUI()

--==================================================
-- MAIN WINDOW
--==================================================

local Main = New("Frame", {
	Name = "Main",
	AnchorPoint = Vector2.new(.5,.5),
	Position = UDim2.fromScale(.5,.5),
	Size = UDim2.fromOffset(540,350),
	BackgroundColor3 = BG,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, Gui)
Corner(Main, 14)

New("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(34,9,16)),
		ColorSequenceKeypoint.new(.45, Color3.fromRGB(13,3,8)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(22,4,10)),
	}),
	Rotation = 90,
}, Main)

local Scale = New("UIScale", {Scale = .01}, Main)
local _, MainGrad = GradStroke(Main, 2)
AddGlow(Main)

--// زخرفة النافذة: إطار داخلي + ألماسات الزوايا + إضاءة علوية + لمعان + شرارات
local MAIN_W, MAIN_H = 540, 350

local TopGlow = New("Frame", {
	Size = UDim2.new(1,0,0,120),
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
	ZIndex = 0,
}, Main)
New("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, .84),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Rotation = 90,
}, TopGlow)

local FXFrame = New("Frame", {
	Position = UDim2.fromOffset(5,5),
	Size = UDim2.new(1,-10,1,-10),
	BackgroundTransparency = 1,
	ZIndex = 1,
}, Main)
Corner(FXFrame, 11)
Stroke(FXFrame, ACCENT, 1, .8)

for _,C in ipairs({{0,0},{1,0},{0,1},{1,1}}) do
	local D = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.new(C[1], C[1] == 0 and 4 or -4, C[2], C[2] == 0 and 4 or -4),
		Size = UDim2.fromOffset(7,7),
		Rotation = 45,
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, FXFrame)
	Stroke(D, ACCENT, 5, .6)
end

-- لمعان قطري يمر كل فترة
local Shimmer = New("Frame", {
	AnchorPoint = Vector2.new(.5,.5),
	Position = UDim2.new(-.3,0,.5,0),
	Size = UDim2.fromOffset(110, 560),
	Rotation = 20,
	BackgroundColor3 = Color3.new(1,1,1),
	BorderSizePixel = 0,
	ZIndex = 1,
}, Main)
New("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(.5, .955),
		NumberSequenceKeypoint.new(1, 1),
	}),
}, Shimmer)
task.spawn(function()
	task.wait(3)
	while Alive do
		Shimmer.Position = UDim2.new(-.3,0,.5,0)
		Tween(Shimmer, 2.4, {Position = UDim2.new(1.3,0,.5,0)}, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		task.wait(9)
	end
end)

-- شرارات صغيرة تطلع داخل النافذة
local WinEmbers = {}
for I = 1, 16 do
	local S = math.random(1,3)
	local F = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Size = UDim2.fromOffset(S,S),
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, Main)
	Corner(F, "full")
	WinEmbers[I] = {
		F = F, X = math.random() * MAIN_W, Y = math.random() * MAIN_H,
		Sp = math.random(8, 22), Amp = math.random(4, 12),
		Fq = math.random(8, 18) / 10, Ph = math.random() * 6.28,
	}
end

local function UpdateWindowFX(dt)
	if not Main.Visible or Scale.Scale < .05 then return end
	local Now = os.clock()
	for _,P in ipairs(WinEmbers) do
		P.Y -= P.Sp * dt
		if P.Y < -6 then
			P.Y = MAIN_H + 6
			P.X = math.random() * MAIN_W
		end
		P.F.Position = UDim2.fromOffset(P.X + math.sin(Now * P.Fq + P.Ph) * P.Amp, P.Y)
		P.F.BackgroundTransparency = .3 + (1 - P.Y / MAIN_H) * .65
	end
end

local function Fit()
	local V = Camera.ViewportSize
	return math.clamp(math.min(V.X/580, V.Y/390), .5, 1.15)
end

-- الشعار الكبير يدور في الخلفية (متمركز خلف منطقة المحتوى)
local BGSymbol = BuildEmblem1(Main, 270, 1, UDim2.new(.5,72,.5,26), .87, 0)

--// Header
local Header = New("Frame", {
	Size = UDim2.new(1,0,0,50),
	BackgroundColor3 = ACCENT_DARK,
	BackgroundTransparency = .8,
	BorderSizePixel = 0,
	ZIndex = 2,
}, Main)
New("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	}),
}, Header)

local HeaderLine = New("Frame", {
	AnchorPoint = Vector2.new(.5,1),
	Position = UDim2.new(.5,0,1,0),
	Size = UDim2.new(1,0,0,1),
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
}, Header)
New("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, .85),
		NumberSequenceKeypoint.new(.5, .1),
		NumberSequenceKeypoint.new(1, .85),
	}),
}, HeaderLine)
local HeaderDiamond = New("Frame", {
	AnchorPoint = Vector2.new(.5,.5),
	Position = UDim2.new(.5,0,1,0),
	Size = UDim2.fromOffset(8,8),
	Rotation = 45,
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
	ZIndex = 3,
}, Header)
Stroke(HeaderDiamond, ACCENT, 5, .6)

local HeaderLogo = BuildEmblem1(Header, 34, 0, UDim2.new(0,30,.5,0), 0, 2)

local TitleLbl = New("TextLabel", {
	AnchorPoint = Vector2.new(0,.5),
	Position = UDim2.new(0,56,.5,-6),
	Size = UDim2.fromOffset(120,22),
	BackgroundTransparency = 1,
	Text = "STORM HUB",
	TextColor3 = Color3.new(1,1,1),
	TextSize = 18,
	Font = FONT_BLACK,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextStrokeColor3 = ACCENT,
	TextStrokeTransparency = .75,
}, Header)
New("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1,1,1)),
		ColorSequenceKeypoint.new(.5, ACCENT_SOFT),
		ColorSequenceKeypoint.new(1, ACCENT),
	}),
	Rotation = 90,
}, TitleLbl)
New("TextLabel", {
	AnchorPoint = Vector2.new(0,.5),
	Position = UDim2.new(0,57,.5,10),
	Size = UDim2.fromOffset(120,12),
	BackgroundTransparency = 1,
	Text = "SJJ_ATRpzx",
	TextColor3 = MUTED,
	TextTransparency = .25,
	TextSize = 9,
	Font = Enum.Font.Code,
	TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

local Tag = New("Frame", {
	AnchorPoint = Vector2.new(0,.5),
	Position = UDim2.new(0,184,.5,-6),
	Size = UDim2.fromOffset(30,16),
	BackgroundColor3 = ACCENT_DARK,
	BorderSizePixel = 0,
}, Header)
Corner(Tag, 5)
Stroke(Tag, ACCENT, 1, .35)
New("TextLabel", {
	Size = UDim2.fromScale(1,1),
	BackgroundTransparency = 1,
	Text = "V7",
	TextColor3 = TEXT,
	TextSize = 10,
	Font = FONT,
}, Tag)

local FPSLabel = New("TextLabel", {
	AnchorPoint = Vector2.new(1,.5),
	Position = UDim2.new(1,-90,.5,0),
	Size = UDim2.fromOffset(70,16),
	BackgroundTransparency = 1,
	Text = "-- FPS",
	TextColor3 = MUTED,
	TextSize = 11,
	Font = FONT,
	TextXAlignment = Enum.TextXAlignment.Right,
}, Header)

local function HeaderButton(Text, Offset)
	local B = New("TextButton", {
		AnchorPoint = Vector2.new(1,.5),
		Position = UDim2.new(1,Offset,.5,0),
		Size = UDim2.fromOffset(28,28),
		BackgroundColor3 = PANEL2,
		Text = Text,
		TextColor3 = TEXT,
		TextSize = 14,
		Font = FONT,
		AutoButtonColor = false,
	}, Header)
	Corner(B, 8)
	Stroke(B, ACCENT, 1, .7)
	Hover(B, function() return {BackgroundColor3 = ACCENT_DARK} end, {BackgroundColor3 = PANEL2})
	return B
end


local CloseBtn = HeaderButton("X", -10)
local MiniBtn = HeaderButton("—", -44)

--// سحب النافذة / الزر العائم
local function MakeDraggable(Handle, Target, ScaleObj, OnClick)
	local Active, Moved = false, false
	local Start, StartPos, Tracked

	Handle.InputBegan:Connect(function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseButton1
		or Input.UserInputType == Enum.UserInputType.Touch then
			Active, Moved = true, false
			Start = Input.Position
			StartPos = Target.Position
			Tracked = Input
		end
	end)

	Bind(UIS.InputChanged, function(Input)
		if not Active then return end
		local Ok = Input.UserInputType == Enum.UserInputType.MouseMovement
			or (Input.UserInputType == Enum.UserInputType.Touch and Input == Tracked)
		if not Ok then return end

		local D = Input.Position - Start
		if D.Magnitude > 6 then Moved = true end
		if Moved then
			local S = ScaleObj and ScaleObj.Scale or 1
			Target.Position = UDim2.new(
				StartPos.X.Scale, StartPos.X.Offset + D.X / S,
				StartPos.Y.Scale, StartPos.Y.Offset + D.Y / S
			)
		end
	end)

	Bind(UIS.InputEnded, function(Input)
		if Active and (Input.UserInputType == Enum.UserInputType.MouseButton1
		or Input.UserInputType == Enum.UserInputType.Touch) then
			Active = false
			if not Moved and OnClick then
				OnClick()
			end
		end
	end)
end

MakeDraggable(Header, Main, Scale)

--// Sidebar + Content
local Sidebar = New("Frame", {
	Position = UDim2.new(0,10,0,58),
	Size = UDim2.new(0,120,1,-68),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = .45,
	BorderSizePixel = 0,
	ZIndex = 2,
}, Main)
Corner(Sidebar, 11)
Stroke(Sidebar, ACCENT, 1, .7)
New("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(255,255,255), Color3.fromRGB(140,110,118)),
	Rotation = 90,
}, Sidebar)

local TabList = New("Frame", {
	Size = UDim2.new(1,0,1,-30),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, Sidebar)
New("UIListLayout", {Padding = UDim.new(0,4), SortOrder = Enum.SortOrder.LayoutOrder}, TabList)
New("UIPadding", {PaddingTop = UDim.new(0,8), PaddingLeft = UDim.new(0,8), PaddingRight = UDim.new(0,8)}, TabList)

New("TextLabel", {
	AnchorPoint = Vector2.new(.5,1),
	Position = UDim2.new(.5,0,1,-6),
	Size = UDim2.new(1,-8,0,18),
	BackgroundTransparency = 1,
	Text = "RightShift = إخفاء",
	TextColor3 = MUTED,
	TextTransparency = .3,
	TextSize = 9,
	Font = FONT,
	ZIndex = 2,
}, Sidebar)

local Content = New("Frame", {
	Position = UDim2.new(0,140,0,58),
	Size = UDim2.new(1,-150,1,-68),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	ZIndex = 2,
}, Main)

--==================================================
-- UI COMPONENTS
--==================================================

local OrderCounter = 0
local function NextOrder()
	OrderCounter += 1
	return OrderCounter
end

local Pages = {}

local function LockScroll(Locked)
	for _,P in pairs(Pages) do
		P.ScrollingEnabled = not Locked
	end
end

local function NewPage(Id)
	local S = New("ScrollingFrame", {
		Size = UDim2.fromScale(1,1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = ACCENT,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = 2,
	}, Content)
	New("UIListLayout", {Padding = UDim.new(0,7), SortOrder = Enum.SortOrder.LayoutOrder}, S)
	New("UIPadding", {PaddingRight = UDim.new(0,6), PaddingBottom = UDim.new(0,6)}, S)
	Pages[Id] = S
	return S
end

local function Card(Parent, Height)
	local F = New("Frame", {
		Size = UDim2.new(1,0,0,Height),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = .3,
		BorderSizePixel = 0,
		LayoutOrder = NextOrder(),
	}, Parent)
	Corner(F, 10)
	New("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255,255,255), Color3.fromRGB(165,140,148)),
		Rotation = 90,
	}, F)
	local S = Stroke(F, ACCENT, 1, .78)

	-- شريط جانبي مضيء
	local Bar = New("Frame", {
		AnchorPoint = Vector2.new(0,.5),
		Position = UDim2.new(0,0,.5,0),
		Size = UDim2.new(0,2,.5,0),
		BackgroundColor3 = ACCENT,
		BackgroundTransparency = .25,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, F)
	Corner(Bar, "full")

	-- خط لمعان علوي
	local H = New("Frame", {
		AnchorPoint = Vector2.new(.5,0),
		Position = UDim2.new(.5,0,0,0),
		Size = UDim2.new(.8,0,0,1),
		BackgroundColor3 = ACCENT_SOFT,
		BackgroundTransparency = .75,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, F)
	New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, H)

	F.MouseEnter:Connect(function() Tween(S, .15, {Transparency = .48}) end)
	F.MouseLeave:Connect(function() Tween(S, .2, {Transparency = .78}) end)
	return F
end

local function CardLabel(Card_, Text)
	return New("TextLabel", {
		Position = UDim2.new(0,12,0,0),
		Size = UDim2.new(1,-100,1,0),
		BackgroundTransparency = 1,
		Text = Text,
		TextColor3 = TEXT,
		TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Font = FONT,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
	}, Card_)
end

local function Section(Parent, Key)
	local H = New("Frame", {
		Size = UDim2.new(1,0,0,24),
		BackgroundTransparency = 1,
		LayoutOrder = NextOrder(),
	}, Parent)

	local D = New("Frame", {
		AnchorPoint = Vector2.new(0,.5),
		Position = UDim2.new(0,5,.5,-1),
		Size = UDim2.fromOffset(6,6),
		Rotation = 45,
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
	}, H)
	Stroke(D, ACCENT, 4, .6)

	local L = New("TextLabel", {
		Position = UDim2.new(0,20,0,0),
		Size = UDim2.new(1,-20,1,-3),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = ACCENT_SOFT,
		TextSize = 11,
		Font = FONT_BLACK,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, H)
	L.Text = Tr(Key)

	local Ln = New("Frame", {
		AnchorPoint = Vector2.new(0,1),
		Position = UDim2.new(0,0,1,0),
		Size = UDim2.new(1,0,0,1),
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
	}, H)
	New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, .25),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, Ln)

	Localized[#Localized + 1] = {Obj = L, Key = Key}
end

local function Toggle(Parent, Text, Default, Callback)
	local C = Card(Parent, 40)
	CardLabel(C, Text)

	local Hit = New("TextButton", {
		Size = UDim2.fromScale(1,1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 1,
	}, C)

	local Sw = New("Frame", {
		AnchorPoint = Vector2.new(1,.5),
		Position = UDim2.new(1,-12,.5,0),
		Size = UDim2.fromOffset(42,22),
		BackgroundColor3 = PANEL2,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, C)
	Corner(Sw, "full")
	Stroke(Sw, ACCENT, 1, .5)
	local Glow = Stroke(Sw, ACCENT, 5, 1)

	local Knob = New("Frame", {
		AnchorPoint = Vector2.new(0,.5),
		Position = UDim2.new(0,3,.5,0),
		Size = UDim2.fromOffset(16,16),
		BackgroundColor3 = MUTED,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, Sw)
	Corner(Knob, "full")
	local KnobGlow = Stroke(Knob, Color3.new(1,1,1), 4, 1)
	New("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255,255,255), Color3.fromRGB(185,185,185)),
		Rotation = 90,
	}, Sw)

	local State = Default or false

	local function Render(Animate)
		local T = Animate and .18 or 0
		Tween(Sw, T, {BackgroundColor3 = State and ACCENT or PANEL2})
		Tween(Knob, T, {
			Position = State and UDim2.new(1,-19,.5,0) or UDim2.new(0,3,.5,0),
			BackgroundColor3 = State and Color3.new(1,1,1) or MUTED,
		})
		Tween(Glow, T, {Transparency = State and .45 or 1})
		Tween(KnobGlow, T, {Transparency = State and .55 or 1})
	end

	Render(false)
	table.insert(ThemeHooks, function() Render(false) end)

	Hit.MouseButton1Click:Connect(function()
		State = not State
		Render(true)
		PlaySFX("Spark", .3, State and 1.15 or .85)
		if Callback then Callback(State) end
		MarkDirty()
	end)

	return C
end

local function Slider(Parent, Text, Min, Max, Default, Callback)
	local C = Card(Parent, 54)

	New("TextLabel", {
		Position = UDim2.new(0,12,0,6),
		Size = UDim2.new(.6,0,0,18),
		BackgroundTransparency = 1,
		Text = Text,
		TextColor3 = TEXT,
		TextSize = 12,
		Font = FONT,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
	}, C)

	local Val = New("TextLabel", {
		AnchorPoint = Vector2.new(1,0),
		Position = UDim2.new(1,-12,0,6),
		Size = UDim2.fromOffset(46,18),
		BackgroundColor3 = ACCENT_DARK,
		BackgroundTransparency = .35,
		Text = tostring(Default),
		TextColor3 = TEXT,
		TextSize = 11,
		Font = FONT_BLACK,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
	}, C)
	Corner(Val, 6)
	Stroke(Val, ACCENT, 1, .55)

	local Track = New("Frame", {
		Position = UDim2.new(0,12,0,35),
		Size = UDim2.new(1,-24,0,8),
		BackgroundColor3 = PANEL2,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, C)
	Corner(Track, "full")

	local Fill = New("Frame", {
		Size = UDim2.fromScale((Default - Min)/(Max - Min), 1),
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, Track)
	Corner(Fill, "full")
	Stroke(Fill, ACCENT, 3, .6)
	New("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(150,150,150), Color3.new(1,1,1)),
	}, Fill)

	local Knob = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.new(1,0,.5,0),
		Size = UDim2.fromOffset(14,14),
		BackgroundColor3 = Color3.new(1,1,1),
		BorderSizePixel = 0,
		ZIndex = 4,
	}, Fill)
	Corner(Knob, "full")
	Stroke(Knob, ACCENT, 2, 0)
	Stroke(Knob, ACCENT, 7, .6)

	local Hit = New("TextButton", {
		Position = UDim2.new(0,0,0,26),
		Size = UDim2.new(1,0,0,26),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 5,
	}, C)

	local Dragging = false

	local function Update(Input)
		local R = math.clamp((Input.Position.X - Track.AbsolutePosition.X) / Track.AbsoluteSize.X, 0, 1)
		local V = math.floor(Min + (Max - Min) * R + .5)
		Fill.Size = UDim2.fromScale(R, 1)
		Val.Text = tostring(V)
		if Callback then Callback(V) end
		MarkDirty()
	end

	Hit.InputBegan:Connect(function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseButton1
		or Input.UserInputType == Enum.UserInputType.Touch then
			Dragging = true
			LockScroll(true)
			Update(Input)
		end
	end)

	Bind(UIS.InputChanged, function(Input)
		if Dragging and (Input.UserInputType == Enum.UserInputType.MouseMovement
		or Input.UserInputType == Enum.UserInputType.Touch) then
			Update(Input)
		end
	end)

	Bind(UIS.InputEnded, function(Input)
		if Dragging and (Input.UserInputType == Enum.UserInputType.MouseButton1
		or Input.UserInputType == Enum.UserInputType.Touch) then
			Dragging = false
			LockScroll(false)
		end
	end)

	local function SetValue(V)
		V = math.clamp(V, Min, Max)
		Fill.Size = UDim2.fromScale((V - Min)/(Max - Min), 1)
		Val.Text = tostring(V)
	end

	return C, SetValue
end

local function Selector(Parent, Text, Options, Default, Callback)
	local C = Card(Parent, 40)
	CardLabel(C, Text)

	local Index = 1
	for I,O in ipairs(Options) do
		if O[1] == Default then Index = I end
	end

	local Btn = New("TextButton", {
		AnchorPoint = Vector2.new(1,.5),
		Position = UDim2.new(1,-8,.5,0),
		Size = UDim2.fromOffset(90,26),
		BackgroundColor3 = ACCENT_DARK,
		Text = "",
		TextColor3 = TEXT,
		TextSize = 11,
		Font = FONT,
		AutoButtonColor = false,
		ZIndex = 2,
	}, C)
	Corner(Btn, 7)
	Stroke(Btn, ACCENT, 1, .4)
	New("UIGradient", {
		Color = ColorSequence.new(Color3.new(1,1,1), Color3.fromRGB(190,190,190)),
		Rotation = 90,
	}, Btn)
	Hover(Btn, function() return {BackgroundColor3 = ACCENT} end, function() return {BackgroundColor3 = ACCENT_DARK} end)

	local function Refresh()
		Btn.Text = Tr(Options[Index][2])
	end
	Refresh()
	table.insert(LangHooks, Refresh)

	Btn.MouseButton1Click:Connect(function()
		Index = Index % #Options + 1
		Refresh()
		if Callback then Callback(Options[Index][1]) end
		MarkDirty()
	end)

	return C
end

local function Button(Parent, Text, Callback)
	local C = Card(Parent, 38)
	local B = New("TextButton", {
		Size = UDim2.fromScale(1,1),
		BackgroundColor3 = ACCENT_DARK,
		BackgroundTransparency = .35,
		Text = Text,
		TextColor3 = TEXT,
		TextSize = 12,
		Font = FONT,
		AutoButtonColor = false,
		ZIndex = 2,
	}, C)
	Corner(B, 9)
	Stroke(B, ACCENT, 1, .55)
	New("UIGradient", {
		Color = ColorSequence.new(Color3.new(1,1,1), Color3.fromRGB(190,190,190)),
		Rotation = 90,
	}, B)
	Hover(B, {BackgroundTransparency = 0}, {BackgroundTransparency = .35})
	B.MouseButton1Click:Connect(function()
		if Callback then Callback() end
	end)
	return C, B
end

--==================================================
-- LOGIC: FOV / ESP / AIM / MOVEMENT / WORLD
--==================================================

local FOVCircle = New("Frame", {
	Name = "FOVCircle",
	AnchorPoint = Vector2.new(.5,.5),
	Position = UDim2.fromScale(.5,.5),
	Size = UDim2.fromOffset(Cfg.FOV*2, Cfg.FOV*2),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 5,
}, Gui)
Corner(FOVCircle, "full")
Stroke(FOVCircle, ACCENT, 1.5, .25)

local function RefreshFOV()
	FOVCircle.Size = UDim2.fromOffset(Cfg.FOV*2, Cfg.FOV*2)
	FOVCircle.Visible = (Cfg.Aim or Cfg.Silent) and Cfg.ShowFOV
end

--// TARGETS (لاعبين + شخصيات آلية)
local NPCCache = {}

local function RefreshNPCs()
	local List = {}
	for _,D in ipairs(workspace:GetDescendants()) do
		if D:IsA("Humanoid") then
			local M = D.Parent
			if M and M:IsA("Model") and M ~= Player.Character
			and not Players:GetPlayerFromCharacter(M)
			and M:FindFirstChild("HumanoidRootPart") then
				List[#List + 1] = M
			end
		end
	end
	NPCCache = List
end

local function SameTeam(P)
	if not P then return false end
	if Player.Team ~= nil and P.Team == Player.Team then return true end
	if not Player.Neutral and not P.Neutral and Player.TeamColor == P.TeamColor then return true end
	return false
end

local function GetTargets(IncludeNPC)
	local List = {}
	for _,P in ipairs(Players:GetPlayers()) do
		if P ~= Player and P.Character then
			List[#List + 1] = {Char = P.Character, P = P}
		end
	end
	if IncludeNPC then
		for _,M in ipairs(NPCCache) do
			List[#List + 1] = {Char = M}
		end
	end
	return List
end

--// ESP
local ESPObjects = {}

local TracerLayer = New("Frame", {
	Name = "Tracers",
	Size = UDim2.fromScale(1,1),
	BackgroundTransparency = 1,
	ZIndex = 3,
}, Gui)

local function ESPRemove(Char)
	local D = ESPObjects[Char]
	if D then
		if D.Highlight then D.Highlight:Destroy() end
		if D.Billboard then D.Billboard:Destroy() end
		if D.Box then D.Box:Destroy() end
		if D.Tracer then D.Tracer:Destroy() end
		ESPObjects[Char] = nil
	end
end

local function ESPRemoveNPCs()
	for Char,D in pairs(ESPObjects) do
		if not D.P then ESPRemove(Char) end
	end
end

local function ESPAdd(Char, Name, P)
	if not Cfg.ESP or not Char or Char == Player.Character then return end

	local Head = Char:FindFirstChild("Head")
	local Hum = Char:FindFirstChildOfClass("Humanoid")
	local Root = Char:FindFirstChild("HumanoidRootPart")
	if not Head or not Hum or not Root then return end

	ESPRemove(Char)

	local HL = New("Highlight", {
		Name = "StormHL",
		Adornee = Char,
		FillColor = ACCENT,
		FillTransparency = .6,
		OutlineColor = ACCENT,
		OutlineTransparency = 0,
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
		Enabled = Cfg.ESPHighlight,
	}, Char)

	local BB = New("BillboardGui", {
		Name = "StormTag",
		Adornee = Head,
		Size = UDim2.fromOffset(150,42),
		StudsOffset = Vector3.new(0,2.7,0),
		AlwaysOnTop = true,
		MaxDistance = 5000,
		Enabled = Cfg.ESPInfo,
	}, Head)

	New("TextLabel", {
		Size = UDim2.new(1,0,0,18),
		BackgroundTransparency = 1,
		Text = Name or Char.Name,
		TextColor3 = TEXT,
		TextStrokeColor3 = Color3.new(0,0,0),
		TextStrokeTransparency = .3,
		TextSize = 14,
		Font = FONT,
	}, BB)

	local Info = New("TextLabel", {
		Position = UDim2.new(0,0,0,18),
		Size = UDim2.new(1,0,0,14),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = ACCENT_SOFT,
		TextStrokeColor3 = Color3.new(0,0,0),
		TextStrokeTransparency = .4,
		TextSize = 11,
		Font = FONT,
	}, BB)

	local HPBG = New("Frame", {
		AnchorPoint = Vector2.new(.5,0),
		Position = UDim2.new(.5,0,0,35),
		Size = UDim2.new(.7,0,0,4),
		BackgroundColor3 = Color3.new(0,0,0),
		BackgroundTransparency = .3,
		BorderSizePixel = 0,
	}, BB)
	Corner(HPBG, "full")

	local HPFill = New("Frame", {
		Size = UDim2.fromScale(1,1),
		BackgroundColor3 = Color3.fromRGB(60,255,120),
		BorderSizePixel = 0,
	}, HPBG)
	Corner(HPFill, "full")

	-- صندوق حول الشخصية (المقاس بالـ studs)
	local Box = New("BillboardGui", {
		Name = "StormBox",
		Adornee = Root,
		Size = UDim2.fromScale(4.2, 6),
		AlwaysOnTop = true,
		MaxDistance = 5000,
		Enabled = Cfg.ESPBox,
	}, Root)
	local BoxFrame = New("Frame", {
		Size = UDim2.fromScale(1,1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, Box)
	local BoxStroke = Stroke(BoxFrame, ACCENT, 1.5, 0)

	-- خط من أسفل الشاشة للهدف
	local Tracer = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Size = UDim2.fromOffset(0,1.5),
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
	}, TracerLayer)

	ESPObjects[Char] = {
		Highlight = HL,
		Billboard = BB,
		Box = Box,
		BoxStroke = BoxStroke,
		Tracer = Tracer,
		Head = Head,
		Root = Root,
		Hum = Hum,
		Info = Info,
		HP = HPFill,
		P = P,
		InRange = true,
	}
end

local function ESPEnableAll()
	for _,P in ipairs(Players:GetPlayers()) do
		if P ~= Player and P.Character then
			task.spawn(ESPAdd, P.Character, P.DisplayName, P)
		end
	end
	if Cfg.NPCESP then
		task.spawn(function()
			RefreshNPCs()
			for _,M in ipairs(NPCCache) do
				ESPAdd(M, M.Name, nil)
			end
		end)
	end
end

local function ESPDisableAll()
	for Char in pairs(ESPObjects) do
		ESPRemove(Char)
	end
end

local ESPTimer = 0
local function ESPUpdate(dt)
	ESPTimer += dt
	local Slow = ESPTimer >= .1
	if Slow then ESPTimer = 0 end

	local CamPos = Camera.CFrame.Position
	local V = Camera.ViewportSize
	local From = Vector2.new(V.X / 2, V.Y)

	for Char,D in pairs(ESPObjects) do
		if not Char.Parent or not D.Head.Parent or not D.Root.Parent then
			ESPRemove(Char)
		else
			if Slow then
				local Dist = math.floor((CamPos - D.Root.Position).Magnitude)
				D.InRange = Dist <= Cfg.ESPDist
				local HP = math.max(0, math.floor(D.Hum.Health))
				local Pct = math.clamp(D.Hum.Health / math.max(D.Hum.MaxHealth, 1), 0, 1)

				local Col = ACCENT
				if Cfg.ESPTeam and D.P and D.P.Team then
					Col = D.P.TeamColor.Color
				end

				D.Highlight.Enabled = Cfg.ESPHighlight and D.InRange
				D.Highlight.FillColor = Col
				D.Highlight.OutlineColor = Col
				D.Billboard.Enabled = Cfg.ESPInfo and D.InRange
				D.Box.Enabled = Cfg.ESPBox and D.InRange
				D.BoxStroke.Color = Col
				D.Tracer.BackgroundColor3 = Col

				local Tool = Char:FindFirstChildOfClass("Tool")
				D.Info.Text = Dist .. "m  |  " .. HP .. " HP" .. (Tool and ("  |  " .. Tool.Name) or "")
				D.HP.Size = UDim2.fromScale(Pct, 1)
				D.HP.BackgroundColor3 = ACCENT:Lerp(Color3.fromRGB(60,255,120), Pct)
			end

			if Cfg.ESPTracer and D.InRange then
				local SP, On = Camera:WorldToViewportPoint(D.Root.Position)
				if On then
					local To = Vector2.new(SP.X, SP.Y)
					local Diff = To - From
					D.Tracer.Position = UDim2.fromOffset((From.X + To.X) / 2, (From.Y + To.Y) / 2)
					D.Tracer.Size = UDim2.fromOffset(Diff.Magnitude, 1.5)
					D.Tracer.Rotation = math.deg(math.atan2(Diff.Y, Diff.X))
					D.Tracer.Visible = true
				else
					D.Tracer.Visible = false
				end
			else
				D.Tracer.Visible = false
			end
		end
	end
end

local function HookPlayer(P)
	if P == Player then return end

	P.CharacterAdded:Connect(function(Char)
		task.spawn(function()
			Char:WaitForChild("Head", 5)
			Char:WaitForChild("Humanoid", 5)
			Char:WaitForChild("HumanoidRootPart", 5)
			task.wait(.2)
			if Cfg.ESP then
				ESPAdd(Char, P.DisplayName, P)
			end
		end)
	end)

	P.CharacterRemoving:Connect(function(Char)
		ESPRemove(Char)
	end)
end

for _,P in ipairs(Players:GetPlayers()) do
	HookPlayer(P)
end
Bind(Players.PlayerAdded, HookPlayer)

--// AIM
local CurrentTarget = nil
local LockGraceStart = nil
local RayParams = RaycastParams.new()
RayParams.FilterType = Enum.RaycastFilterType.Exclude

local function GetAimPart(Char)
	local Root = Char:FindFirstChild("HumanoidRootPart")
	if Cfg.Part == "Head" then
		return Char:FindFirstChild("Head") or Root
	elseif Cfg.Part == "Torso" then
		return Char:FindFirstChild("UpperTorso") or Char:FindFirstChild("Torso") or Root
	end
	return Root
end

local function ValidChar(Char, P)
	if not Char or not Char.Parent or Char == Player.Character then return false end

	local Hum = Char:FindFirstChildOfClass("Humanoid")
	if not Hum or Hum.Health <= 0 then return false end
	if Char:FindFirstChildOfClass("ForceField") then return false end
	if P and Cfg.TeamCheck and SameTeam(P) then return false end

	return GetAimPart(Char) ~= nil
end

local function IsVisible(Part, Char)
	RayParams.FilterDescendantsInstances = {Player.Character, Char}
	local Origin = Camera.CFrame.Position
	return workspace:Raycast(Origin, Part.Position - Origin, RayParams) == nil
end

local function FindTarget()
	local V = Camera.ViewportSize
	local Center = Vector2.new(V.X/2, V.Y/2)
	local CamPos = Camera.CFrame.Position
	local Best, BestScore = nil, nil

	for _,T in ipairs(GetTargets(Cfg.NPCAim)) do
		if ValidChar(T.Char, T.P) then
			local Part = GetAimPart(T.Char)
			local Dist = (Part.Position - CamPos).Magnitude

			if Dist <= Cfg.AimDist then
				local SP, On = Camera:WorldToViewportPoint(Part.Position)
				if On then
					local D = (Vector2.new(SP.X, SP.Y) - Center).Magnitude
					local Visible = IsVisible(Part, T.Char)
					if D <= Cfg.FOV and (not Cfg.WallCheck or Visible) then
						local Score

						if Cfg.Priority == "Dist" then
							Score = Dist
						elseif Cfg.Priority == "HP" then
							Score = T.Char:FindFirstChildOfClass("Humanoid").Health
						elseif Cfg.Priority == "Smart" then
							-- تقييم مرجّح: يدمج قرب المؤشر + المسافة + الصحة + سهولة الإصابة (سرعة الهدف ورؤيته)
							local Hum = T.Char:FindFirstChildOfClass("Humanoid")
							local CrossN = D / math.max(Cfg.FOV, 1)
							local DistN = Dist / math.max(Cfg.AimDist, 1)
							local HPN = Hum and (Hum.Health / math.max(Hum.MaxHealth, 1)) or 1
							local Speed = Part.AssemblyLinearVelocity.Magnitude
							local SpeedN = math.clamp(Speed / 40, 0, 1)
							local VisPenalty = (not Cfg.WallCheck and not Visible) and .25 or 0
							Score = CrossN * .42 + DistN * .22 + HPN * .16 + SpeedN * .15 + VisPenalty
						else
							Score = D
						end

						if not BestScore or Score < BestScore then
							Best, BestScore = T.Char, Score
						end
					end
				end
			end
		end
	end

	return Best
end

-- يحسم هوية الهدف الحالي (يستخدمه كل من تحريك الكاميرا و Silent Aim، حتى يبقوا متفقين دائماً على نفس الشخص)
local function ResolveLockedTarget()
	if not (Cfg.Aim or Cfg.Silent) then
		CurrentTarget = nil
		LockGraceStart = nil
		return nil
	end

	local KeepLock = false
	if Cfg.Lock and CurrentTarget then
		local P = Players:GetPlayerFromCharacter(CurrentTarget)
		local Valid = ValidChar(CurrentTarget, P)
		local Part = Valid and GetAimPart(CurrentTarget)

		if not Part then
			-- الهدف مات أو غادر أو تغيّر فريقه: فك القفل فوراً
			KeepLock = false
			LockGraceStart = nil
		elseif not Cfg.WallCheck or IsVisible(Part, CurrentTarget) then
			-- الهدف ما يزال صالح ومرئي: استمر بالقفل، ولا يفلت حتى لو مات أو تحرك لاعب ثاني جنبه
			KeepLock = true
			LockGraceStart = nil
		else
			-- انقطعت الرؤية مؤقتاً (جسم لاعب آخر يمر، دخان، إلخ): لا تفك القفل فوراً، أعطِ مهلة قصيرة
			LockGraceStart = LockGraceStart or os.clock()
			KeepLock = (os.clock() - LockGraceStart) * 1000 < Cfg.LockGrace
		end
	else
		LockGraceStart = nil
	end

	if not KeepLock then
		CurrentTarget = FindTarget()
		LockGraceStart = nil
	end

	return CurrentTarget
end

local CamScriptable = false
local function SetCamScriptable(On)
	if On == CamScriptable then return end
	CamScriptable = On
	pcall(function()
		Camera.CameraType = On and Enum.CameraType.Scriptable or Enum.CameraType.Custom
	end)
end

local function AimStep(dt)
	Camera = workspace.CurrentCamera

	local Target = ResolveLockedTarget()

	-- Silent Aim تستخدم نفس Target أعلاه عبر CurrentTarget، فقط الكاميرا تخضع لهذه الشروط
	local WantsCam = Cfg.Aim and Target ~= nil and Cfg.AimMode ~= "Mouse"
	if WantsCam and Cfg.HoldAim and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		WantsCam = false
	end

	if not WantsCam then
		SetCamScriptable(false)
		if not Target or not Cfg.Aim then return end
		if Cfg.AimMode ~= "Mouse" then return end
	end

	local Part = GetAimPart(Target)
	if not Part then
		CurrentTarget = nil
		SetCamScriptable(false)
		return
	end

	local Pos = Part.Position
	if Cfg.Pred > 0 then
		Pos += Part.AssemblyLinearVelocity * (Cfg.Pred / 500)
	end

	local Speed = 4 + (100 - Cfg.Smooth) * .6
	local Alpha = 1 - math.exp(-Speed * dt)

	if Cfg.AimMode == "Mouse" and typeof(mousemoverel) == "function" then
		SetCamScriptable(false)
		local SP, On = Camera:WorldToViewportPoint(Pos)
		if On then
			local Delta = Vector2.new(SP.X, SP.Y) - UIS:GetMouseLocation()
			pcall(mousemoverel, Delta.X * Alpha, Delta.Y * Alpha)
		end
	elseif WantsCam then
		-- نأخذ تحكم الكاميرا بالكامل مؤقتاً (Scriptable) حتى لا تصارعنا كاميرا روبلوكس الافتراضية
		SetCamScriptable(true)
		local Desired = CFrame.lookAt(Camera.CFrame.Position, Pos)
		Camera.CFrame = Camera.CFrame:Lerp(Desired, Alpha)
	end
end

RunService:BindToRenderStep("StormHub_Aim", Enum.RenderPriority.Camera.Value + 1, function(dt)
	pcall(AimStep, dt)
end)

--// SILENT AIM (يحتاج منفّذ يدعم hookmetamethod)
local Env = (typeof(getgenv) == "function" and getgenv()) or _G
Env.StormHubShared = Env.StormHubShared or {}
local Shared = Env.StormHubShared
Shared.Enabled, Shared.Pos, Shared.Part, Shared.Chance = false, nil, nil, 100

local SilentSupported = typeof(hookmetamethod) == "function"
	and typeof(getnamecallmethod) == "function"
	and typeof(checkcaller) == "function"

if SilentSupported and not Shared.Installed then
	local Ok, Err = pcall(function()
		local Mouse = Player:GetMouse()
		local Wrap = (typeof(newcclosure) == "function") and newcclosure or function(F) return F end

		local OldIndex
		OldIndex = hookmetamethod(game, "__index", Wrap(function(Self, Key)
			if Shared.Enabled and Shared.Pos and Self == Mouse and not checkcaller() then
				if Key == "Hit" and math.random(1, 100) <= Shared.Chance then
					return CFrame.new(Shared.Pos)
				elseif Key == "Target" and Shared.Part then
					return Shared.Part
				end
			end
			return OldIndex(Self, Key)
		end))

		local OldNamecall
		OldNamecall = hookmetamethod(game, "__namecall", Wrap(function(Self, ...)
			if Shared.Enabled and Shared.Pos and not checkcaller() then
				local Method = getnamecallmethod()
				local Args = table.pack(...)

				if Self == workspace then
					if Method == "Raycast" and typeof(Args[1]) == "Vector3" and typeof(Args[2]) == "Vector3"
					and Args[2].Magnitude > 0 and math.random(1, 100) <= Shared.Chance then
						Args[2] = (Shared.Pos - Args[1]).Unit * Args[2].Magnitude
						return OldNamecall(Self, table.unpack(Args, 1, Args.n))
					elseif (Method == "FindPartOnRay" or Method == "FindPartOnRayWithIgnoreList" or Method == "FindPartOnRayWithWhitelist")
					and typeof(Args[1]) == "Ray" and math.random(1, 100) <= Shared.Chance then
						local R = Args[1]
						Args[1] = Ray.new(R.Origin, (Shared.Pos - R.Origin).Unit * R.Direction.Magnitude)
						return OldNamecall(Self, table.unpack(Args, 1, Args.n))
					end
				elseif Self == workspace.CurrentCamera and (Method == "ScreenPointToRay" or Method == "ViewportPointToRay") then
					local R = OldNamecall(Self, ...)
					if math.random(1, 100) <= Shared.Chance then
						return Ray.new(R.Origin, (Shared.Pos - R.Origin).Unit)
					end
					return R
				end
			end
			return OldNamecall(Self, ...)
		end))
	end)
	if Ok then
		Shared.Installed = true
	else
		SilentSupported = false
		warn("Storm Hub: Silent Aim غير مدعوم في هذا المنفّذ | " .. tostring(Err))
	end
end

local function SilentStep()
	Shared.Enabled = Cfg.Silent and SilentSupported and true or false
	Shared.Chance = Cfg.SilentChance
	if not Shared.Enabled then
		Shared.Pos, Shared.Part = nil, nil
		return
	end
	-- نفس الهدف المقفول المستخدم بالكاميرا بالضبط (CurrentTarget)، وليس بحثاً منفصلاً
	local T = CurrentTarget
	local Part = T and GetAimPart(T)
	if Part then
		local Pos = Part.Position
		if Cfg.Pred > 0 then
			Pos += Part.AssemblyLinearVelocity * (Cfg.Pred / 500)
		end
		Shared.Pos, Shared.Part = Pos, Part
	else
		Shared.Pos, Shared.Part = nil, nil
	end
end

--// HITBOX EXPANDER
local HitboxSaved = {}

local function HitboxStep()
	if Cfg.Hitbox then
		local S = Cfg.HitboxSize
		for _,T in ipairs(GetTargets(Cfg.NPCAim)) do
			if ValidChar(T.Char, T.P) then
				local R = T.Char:FindFirstChild("HumanoidRootPart")
				if R then
					if not HitboxSaved[R] then
						HitboxSaved[R] = {R.Size, R.Transparency, R.CanCollide}
					end
					R.Size = Vector3.new(S, S, S)
					R.Transparency = .75
					R.CanCollide = false
				end
			end
		end
	elseif next(HitboxSaved) then
		for R,V in pairs(HitboxSaved) do
			if R.Parent then
				R.Size, R.Transparency, R.CanCollide = V[1], V[2], V[3]
			end
		end
		HitboxSaved = {}
	end
end


--// HELPERS
local function GetRoot()
	local Char = Player.Character
	return Char and Char:FindFirstChild("HumanoidRootPart")
end

local function GetHum()
	local Char = Player.Character
	return Char and Char:FindFirstChildOfClass("Humanoid")
end

--// MOVEMENT
local WasApplied = false
local OrigWalk, OrigJump = 16, 50

local function ApplyMovement()
	local Hum = GetHum()
	if not Hum then return end

	if Cfg.Speed or Cfg.Jump then
		if not WasApplied then
			WasApplied = true
			OrigWalk, OrigJump = Hum.WalkSpeed, Hum.JumpPower
		end
		Hum.UseJumpPower = true
		if Cfg.Speed then
			Hum.WalkSpeed = (Cfg.SpeedMode == "Walk") and Cfg.SpeedValue or OrigWalk
		end
		if Cfg.Jump then Hum.JumpPower = Cfg.JumpValue end
	elseif WasApplied then
		WasApplied = false
		Hum.WalkSpeed = OrigWalk
		Hum.JumpPower = OrigJump
	end
end

Bind(Player.CharacterAdded, function(Char)
	WasApplied = false
	Char:WaitForChild("Humanoid")
	task.wait()
	ApplyMovement()
end)

--// FLY
local FlyActive = false

local function FlyStep(dt)
	local Hum, Root = GetHum(), GetRoot()

	if Cfg.Fly and Hum and Root then
		if not FlyActive then
			FlyActive = true
			Hum.PlatformStand = true
			Hum.AutoRotate = false
		end

		-- نقرأ الأزرار مباشرة بدل MoveDirection (MoveDirection يتوقف أثناء PlatformStand بأغلب الألعاب)
		local CamCF = Camera.CFrame
		local Flat = Vector3.new(CamCF.LookVector.X, 0, CamCF.LookVector.Z)
		if Flat.Magnitude > .01 then Flat = Flat.Unit end
		local Right = CamCF.RightVector

		local Dir = Vector3.zero
		if UIS:IsKeyDown(Enum.KeyCode.W) or UIS:IsKeyDown(Enum.KeyCode.Up) then Dir += CamCF.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.S) or UIS:IsKeyDown(Enum.KeyCode.Down) then Dir -= CamCF.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.A) or UIS:IsKeyDown(Enum.KeyCode.Left) then Dir -= Right end
		if UIS:IsKeyDown(Enum.KeyCode.D) or UIS:IsKeyDown(Enum.KeyCode.Right) then Dir += Right end
		if UIS:IsKeyDown(Enum.KeyCode.Space) then Dir += Vector3.new(0,1,0) end
		if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.LeftShift) then Dir -= Vector3.new(0,1,0) end

		if Dir.Magnitude > 0 then Dir = Dir.Unit end

		-- وجّه الجسم أفقياً باتجاه نظر الكاميرا (دون التأثير على الموضع)
		if Flat.Magnitude > .01 then
			Root.CFrame = CFrame.new(Root.Position, Root.Position + Flat)
		end
		Root.AssemblyLinearVelocity = Dir * Cfg.FlySpeed
		Root.AssemblyAngularVelocity = Vector3.zero
	elseif FlyActive then
		FlyActive = false
		if Hum then
			Hum.PlatformStand = false
			Hum.AutoRotate = true
		end
		if Root then Root.AssemblyLinearVelocity = Vector3.zero end
	end
end

--// NOCLIP
Bind(RunService.Stepped, function()
	if not Cfg.Noclip then return end
	local Char = Player.Character
	if not Char then return end
	for _,Part in ipairs(Char:GetDescendants()) do
		if Part:IsA("BasePart") and Part.CanCollide then
			Part.CanCollide = false
		end
	end
end)

--// INFINITE JUMP
Bind(UIS.JumpRequest, function()
	if not Cfg.InfJump then return end
	local Hum = GetHum()
	if Hum then
		Hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)

--// JUMP IMPULSE
Bind(UIS.JumpRequest, function()
	if not Cfg.Jump then return end
	local Root, Hum = GetRoot(), GetHum()
	if Root and Hum then
		task.defer(function()
			local V = Root.AssemblyLinearVelocity
			Root.AssemblyLinearVelocity = Vector3.new(V.X, Cfg.JumpValue, V.Z)
		end)
	end
end)

--// ANTI AFK
Bind(Player.Idled, function()
	if not Cfg.AntiAFK then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end)

--// CLICK TELEPORT (Ctrl + كليك)
Bind(UIS.InputBegan, function(Input, Processed)
	if Processed or not Cfg.ClickTP then return end
	if Input.UserInputType == Enum.UserInputType.MouseButton1 and UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
		local Root = GetRoot()
		if not Root then return end
		local Loc = UIS:GetMouseLocation()
		local Ray = Camera:ViewportPointToRay(Loc.X, Loc.Y)
		RayParams.FilterDescendantsInstances = {Player.Character}
		local R = workspace:Raycast(Ray.Origin, Ray.Direction * 3000, RayParams)
		if R then
			Root.CFrame = CFrame.new(R.Position + Vector3.new(0, 3.5, 0))
		end
	end
end)

--// الانتقال واللاعبين
local SavedCF = nil
local NextIdx = 0

local function NearestPlayerChar()
	local Root = GetRoot()
	if not Root then return nil end
	local Best, BestD = nil, nil
	for _,P in ipairs(Players:GetPlayers()) do
		local C = P ~= Player and P.Character
		local T = C and C:FindFirstChild("HumanoidRootPart")
		local H = C and C:FindFirstChildOfClass("Humanoid")
		if T and H and H.Health > 0 then
			local D = (T.Position - Root.Position).Magnitude
			if not BestD or D < BestD then Best, BestD = C, D end
		end
	end
	return Best
end

local function TeleportToChar(Char)
	local Root = GetRoot()
	local T = Char and Char:FindFirstChild("HumanoidRootPart")
	if Root and T then
		Root.CFrame = T.CFrame * CFrame.new(0, 0, 3)
	end
end

local function NextPlayerChar()
	local List = {}
	for _,P in ipairs(Players:GetPlayers()) do
		local C = P ~= Player and P.Character
		if C and C:FindFirstChild("HumanoidRootPart") then
			List[#List + 1] = C
		end
	end
	if #List == 0 then return nil end
	NextIdx = NextIdx % #List + 1
	return List[NextIdx]
end

--// EXTRA (سرعة انتقال / قفز تلقائي / إطلاق تلقائي / مراقبة / شخصيات آلية)
local NPCTick = 0
local LastShot = 0
local SpecOn = false

local function Click()
	if typeof(mouse1click) == "function" then
		pcall(mouse1click)
		return
	end
	pcall(function()
		local VIM = game:GetService("VirtualInputManager")
		local P = UIS:GetMouseLocation()
		VIM:SendMouseButtonEvent(P.X, P.Y, 0, true, game, 0)
		VIM:SendMouseButtonEvent(P.X, P.Y, 0, false, game, 0)
	end)
end

local function TriggerStep()
	if not Cfg.Trigger or os.clock() - LastShot < (Cfg.TriggerDelay / 1000 + .05) then return end

	local V = Camera.ViewportSize
	local Ray = Camera:ViewportPointToRay(V.X / 2, V.Y / 2)
	RayParams.FilterDescendantsInstances = {Player.Character}
	local R = workspace:Raycast(Ray.Origin, Ray.Direction * Cfg.AimDist, RayParams)
	if not R then return end

	local Char = R.Instance:FindFirstAncestorOfClass("Model")
	while Char and not Char:FindFirstChildOfClass("Humanoid") do
		Char = Char.Parent and Char.Parent:FindFirstAncestorOfClass("Model")
	end
	if not Char then return end

	local P = Players:GetPlayerFromCharacter(Char)
	if (P or Cfg.NPCAim) and ValidChar(Char, P) then
		LastShot = os.clock()
		Click()
	end
end

local function ExtraStep(dt)
	local Hum, Root = GetHum(), GetRoot()

	if Cfg.NPCAim or Cfg.NPCESP then
		NPCTick -= dt
		if NPCTick <= 0 then
			NPCTick = 4
			RefreshNPCs()
			if Cfg.ESP and Cfg.NPCESP then
				for _,M in ipairs(NPCCache) do
					if not ESPObjects[M] then ESPAdd(M, M.Name, nil) end
				end
			end
		end
	end

	if Cfg.Speed and Cfg.SpeedMode == "CFrame" and Hum and Root and Hum.MoveDirection.Magnitude > 0 then
		local Extra = math.max(0, Cfg.SpeedValue - OrigWalk)
		Root.CFrame += Hum.MoveDirection * Extra * dt
	end

	if Cfg.Bhop and Hum and UIS:IsKeyDown(Enum.KeyCode.Space) and Hum.FloorMaterial ~= Enum.Material.Air then
		Hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end

	if Cfg.Speed and Cfg.SpeedMode == "Vel" and Hum and Root and Hum.MoveDirection.Magnitude > 0 then
		local M, V = Hum.MoveDirection, Root.AssemblyLinearVelocity
		Root.AssemblyLinearVelocity = Vector3.new(M.X * Cfg.SpeedValue, V.Y, M.Z * Cfg.SpeedValue)
	end

	SilentStep()
	TriggerStep()

	if Cfg.Spectate then
		local T = NearestPlayerChar()
		local TH = T and T:FindFirstChildOfClass("Humanoid")
		if TH then
			SpecOn = true
			if Camera.CameraSubject ~= TH then Camera.CameraSubject = TH end
		end
	elseif SpecOn then
		SpecOn = false
		if Hum then Camera.CameraSubject = Hum end
	end
end

--// WORLD (جاذبية / إضاءة / ضباب / وقت / كاميرا)
local GravOn, FBOn, FOVOn, FogOn, TimeOn, ZoomOn = false, false, false, false, false, false
local FBSaved, FogSaved, TimeSaved, ZoomSaved = {}, {}, nil, {}

local function WorldStep()
	if Cfg.Gravity then
		GravOn = true
		workspace.Gravity = Cfg.GravityValue
	elseif GravOn then
		GravOn = false
		workspace.Gravity = OrigGravity
	end

	if Cfg.Fullbright then
		if not FBOn then
			FBOn = true
			FBSaved = {
				Brightness = Lighting.Brightness,
				ClockTime = Lighting.ClockTime,
				FogEnd = Lighting.FogEnd,
				GlobalShadows = Lighting.GlobalShadows,
				Ambient = Lighting.Ambient,
				OutdoorAmbient = Lighting.OutdoorAmbient,
			}
		end
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.FogEnd = 1e6
		Lighting.GlobalShadows = false
		Lighting.Ambient = Color3.fromRGB(180,180,180)
		Lighting.OutdoorAmbient = Color3.fromRGB(180,180,180)
	elseif FBOn then
		FBOn = false
		for K,V in pairs(FBSaved) do
			Lighting[K] = V
		end
	end

	if Cfg.NoFog then
		local Atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if not FogOn then
			FogOn = true
			FogSaved = {FogEnd = Lighting.FogEnd, Density = Atm and Atm.Density}
		end
		Lighting.FogEnd = 1e6
		if Atm then Atm.Density = 0 end
	elseif FogOn then
		FogOn = false
		Lighting.FogEnd = FogSaved.FogEnd
		local Atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if Atm and FogSaved.Density then Atm.Density = FogSaved.Density end
	end

	if Cfg.TimeLock then
		if not TimeOn then
			TimeOn = true
			TimeSaved = Lighting.ClockTime
		end
		Lighting.ClockTime = Cfg.TimeValue
	elseif TimeOn then
		TimeOn = false
		if TimeSaved then Lighting.ClockTime = TimeSaved end
	end

	if Cfg.CamFOV then
		FOVOn = true
		Camera.FieldOfView = Cfg.CamFOVValue
	elseif FOVOn then
		FOVOn = false
		Camera.FieldOfView = 70
	end

	if Cfg.Zoom then
		if not ZoomOn then
			ZoomOn = true
			ZoomSaved = {Max = Player.CameraMaxZoomDistance, Min = Player.CameraMinZoomDistance}
		end
		Player.CameraMaxZoomDistance = 1000
		Player.CameraMinZoomDistance = .5
	elseif ZoomOn then
		ZoomOn = false
		Player.CameraMaxZoomDistance = ZoomSaved.Max
		Player.CameraMinZoomDistance = ZoomSaved.Min
	end
end

--// X-RAY
local XrayParts = {}

local function SetXray(On)
	if On then
		task.spawn(function()
			local N = 0
			for _,D in ipairs(workspace:GetDescendants()) do
				if not Cfg.Xray then break end
				if D:IsA("BasePart") and D.Transparency < .6 then
					local M = D:FindFirstAncestorOfClass("Model")
					if not (M and M:FindFirstChildOfClass("Humanoid")) then
						XrayParts[#XrayParts + 1] = D
						pcall(function() D.LocalTransparencyModifier = .6 end)
					end
				end
				N += 1
				if N % 400 == 0 then task.wait() end
			end
		end)
	else
		for _,D in ipairs(XrayParts) do
			pcall(function() D.LocalTransparencyModifier = 0 end)
		end
		XrayParts = {}
	end
end

--// تخفيف الجرافيكس
local function BoostFPS()
	task.spawn(function()
		pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
		Lighting.GlobalShadows = false
		local N = 0
		for _,D in ipairs(workspace:GetDescendants()) do
			if D:IsA("ParticleEmitter") or D:IsA("Trail") or D:IsA("Smoke") or D:IsA("Fire") or D:IsA("Sparkles") then
				pcall(function() D.Enabled = false end)
			elseif D:IsA("BasePart") then
				pcall(function() D.CastShadow = false end)
			elseif D:IsA("Decal") or D:IsA("Texture") then
				pcall(function() D.Transparency = 1 end)
			end
			N += 1
			if N % 400 == 0 then task.wait() end
		end
	end)
end

--// السيرفر
local function ServerHop()
	task.spawn(function()
		local Ok, Res = pcall(function()
			return HttpService:JSONDecode(game:HttpGet(
				"https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
		end)
		if Ok and type(Res) == "table" and Res.data then
			for _,S in ipairs(Res.data) do
				if S.id ~= game.JobId and S.playing < S.maxPlayers then
					pcall(function()
						TeleportService:TeleportToPlaceInstance(game.PlaceId, S.id, Player)
					end)
					return
				end
			end
		end
	end)
end

--==================================================
-- PAGES
--==================================================

local AimPage = NewPage("aim")
local ESPPage = NewPage("esp")
local PlayerPage = NewPage("player")
local WorldPage = NewPage("world")
local SettingsPage = NewPage("settings")
local InfoPage = NewPage("info")

--// التصويب
Section(AimPage, "التصويب")
Toggle(AimPage, "تفعيل التصويب", Cfg.Aim, function(V)
	Cfg.Aim = V
	if not V then CurrentTarget = nil end
	RefreshFOV()
end)
Toggle(AimPage, "قفل الهدف", Cfg.Lock, function(V)
	Cfg.Lock = V
	CurrentTarget = nil
	LockGraceStart = nil
end)
Slider(AimPage, "مهلة ثبات القفل عند انقطاع الرؤية", 0, 1000, Cfg.LockGrace, function(V) Cfg.LockGrace = V end)
Toggle(AimPage, "التصويب بالضغط (كليك يمين)", Cfg.HoldAim, function(V)
	Cfg.HoldAim = V
end)

Section(AimPage, "الفلاتر")
Toggle(AimPage, "تجاهل أفراد فريقي", Cfg.TeamCheck, function(V) Cfg.TeamCheck = V end)
Toggle(AimPage, "فحص الجدران", Cfg.WallCheck, function(V) Cfg.WallCheck = V end)
Selector(AimPage, "جزء الهدف", {{"Head","الرأس"},{"Torso","الجسم"},{"Root","المركز"}}, Cfg.Part, function(V)
	Cfg.Part = V
end)

Section(AimPage, "المدى والنعومة")
Toggle(AimPage, "إظهار الدائرة", Cfg.ShowFOV, function(V)
	Cfg.ShowFOV = V
	RefreshFOV()
end)
Slider(AimPage, "مدى التصويب", 20, 600, Cfg.FOV, function(V)
	Cfg.FOV = V
	RefreshFOV()
end)
Slider(AimPage, "نعومة التصويب", 1, 100, Cfg.Smooth, function(V)
	Cfg.Smooth = V
end)

Section(AimPage, "ميزات متقدمة")
Selector(AimPage, "طريقة التصويب", {{"Camera","الكاميرا"},{"Mouse","الماوس"}}, Cfg.AimMode, function(V) Cfg.AimMode = V end)
Selector(AimPage, "أولوية الهدف", {{"Cross","الأقرب للمؤشر"},{"Dist","الأقرب مسافة"},{"HP","الأقل صحة"},{"Smart","ذكي"}}, Cfg.Priority, function(V) Cfg.Priority = V end)
Slider(AimPage, "أقصى مسافة للتصويب", 50, 3000, Cfg.AimDist, function(V) Cfg.AimDist = V end)
Slider(AimPage, "توقّع حركة الهدف", 0, 100, Cfg.Pred, function(V) Cfg.Pred = V end)
Toggle(AimPage, "استهداف الشخصيات الآلية (NPC)", Cfg.NPCAim, function(V)
	Cfg.NPCAim = V
	if V then task.spawn(RefreshNPCs) end
end)
Toggle(AimPage, "الإطلاق التلقائي (Trigger)", Cfg.Trigger, function(V) Cfg.Trigger = V end)
Slider(AimPage, "تأخير الإطلاق", 0, 300, Cfg.TriggerDelay, function(V) Cfg.TriggerDelay = V end)

Section(AimPage, "الاستهداف التلقائي")
Toggle(AimPage, "استهداف الهدف (Silent Aim)", Cfg.Silent, function(V)
	Cfg.Silent = V
	RefreshFOV()
	if V and not SilentSupported then
		warn("Storm Hub: Silent Aim يحتاج منفّذ يدعم hookmetamethod")
	end
end)
Slider(AimPage, "نسبة الإصابة", 1, 100, Cfg.SilentChance, function(V) Cfg.SilentChance = V end)
Toggle(AimPage, "توسيع صناديق الإصابة (Hitbox)", Cfg.Hitbox, function(V) Cfg.Hitbox = V end)
Slider(AimPage, "حجم الصندوق", 2, 40, Cfg.HitboxSize, function(V) Cfg.HitboxSize = V end)

--// الرؤية
Section(ESPPage, "كشف اللاعبين")
Toggle(ESPPage, "تفعيل الكشف", Cfg.ESP, function(V)
	Cfg.ESP = V
	if V then ESPEnableAll() else ESPDisableAll() end
end)
Toggle(ESPPage, "توهج الجسم", Cfg.ESPHighlight, function(V) Cfg.ESPHighlight = V end)
Toggle(ESPPage, "الاسم والمسافة والصحة", Cfg.ESPInfo, function(V) Cfg.ESPInfo = V end)
Slider(ESPPage, "أقصى مسافة للكشف", 100, 5000, Cfg.ESPDist, function(V)
	Cfg.ESPDist = V
end)
Toggle(ESPPage, "صناديق الكشف (Box)", Cfg.ESPBox, function(V) Cfg.ESPBox = V end)
Toggle(ESPPage, "خطوط الكشف (Tracers)", Cfg.ESPTracer, function(V) Cfg.ESPTracer = V end)
Toggle(ESPPage, "ألوان الفرق", Cfg.ESPTeam, function(V) Cfg.ESPTeam = V end)
Toggle(ESPPage, "كشف الشخصيات الآلية (NPC)", Cfg.NPCESP, function(V)
	Cfg.NPCESP = V
	if V then
		if Cfg.ESP then ESPEnableAll() end
	else
		ESPRemoveNPCs()
	end
end)

--// اللاعب
Section(PlayerPage, "السرعة")
Toggle(PlayerPage, "تفعيل السرعة", Cfg.Speed, function(V) Cfg.Speed = V end)
Slider(PlayerPage, "قيمة السرعة", 1, 300, Cfg.SpeedValue, function(V) Cfg.SpeedValue = V end)
Selector(PlayerPage, "طريقة السرعة", {{"Walk","عادية"},{"CFrame","انتقال"},{"Vel","دفع"}}, Cfg.SpeedMode, function(V) Cfg.SpeedMode = V end)

Section(PlayerPage, "القفز")
Toggle(PlayerPage, "تفعيل القفز", Cfg.Jump, function(V) Cfg.Jump = V end)
Slider(PlayerPage, "قوة القفز", 1, 300, Cfg.JumpValue, function(V) Cfg.JumpValue = V end)
Toggle(PlayerPage, "قفز لا نهائي", Cfg.InfJump, function(V) Cfg.InfJump = V end)

Section(PlayerPage, "الطيران")
Toggle(PlayerPage, "تفعيل الطيران", Cfg.Fly, function(V) Cfg.Fly = V end)
Slider(PlayerPage, "سرعة الطيران", 10, 300, Cfg.FlySpeed, function(V) Cfg.FlySpeed = V end)

Section(PlayerPage, "الفيزياء")
Toggle(PlayerPage, "اختراق الجدران (Noclip)", Cfg.Noclip, function(V) Cfg.Noclip = V end)
Toggle(PlayerPage, "تغيير الجاذبية", Cfg.Gravity, function(V) Cfg.Gravity = V end)
Slider(PlayerPage, "قيمة الجاذبية", 0, 300, Cfg.GravityValue, function(V) Cfg.GravityValue = V end)

Section(PlayerPage, "التنقل")
Toggle(PlayerPage, "قفز تلقائي (Bhop)", Cfg.Bhop, function(V) Cfg.Bhop = V end)
Toggle(PlayerPage, "انتقال بالنقر (Ctrl + كليك)", Cfg.ClickTP, function(V) Cfg.ClickTP = V end)
Button(PlayerPage, "حفظ الموقع", function()
	local R = GetRoot()
	if R then SavedCF = R.CFrame end
end)
Button(PlayerPage, "الانتقال للموقع المحفوظ", function()
	local R = GetRoot()
	if R and SavedCF then R.CFrame = SavedCF end
end)

Section(PlayerPage, "اللاعبين")
Button(PlayerPage, "انتقال لأقرب لاعب", function() TeleportToChar(NearestPlayerChar()) end)
Button(PlayerPage, "انتقال للاعب التالي", function() TeleportToChar(NextPlayerChar()) end)
Toggle(PlayerPage, "مراقبة أقرب لاعب", Cfg.Spectate, function(V) Cfg.Spectate = V end)

--// العالم
Section(WorldPage, "الرؤية والإضاءة")
Toggle(WorldPage, "إضاءة كاملة (Fullbright)", Cfg.Fullbright, function(V) Cfg.Fullbright = V end)
Toggle(WorldPage, "تغيير زاوية الكاميرا", Cfg.CamFOV, function(V) Cfg.CamFOV = V end)
Slider(WorldPage, "زاوية الكاميرا", 30, 120, Cfg.CamFOVValue, function(V) Cfg.CamFOVValue = V end)

Section(WorldPage, "أدوات")
Toggle(WorldPage, "منع الطرد لعدم النشاط", Cfg.AntiAFK, function(V) Cfg.AntiAFK = V end)
Button(WorldPage, "إعادة إحياء الشخصية", function()
	local Char = Player.Character
	local Hum = Char and Char:FindFirstChildOfClass("Humanoid")
	if Hum then Hum.Health = 0 end
end)
Button(WorldPage, "إعادة الدخول للسيرفر", function()
	pcall(function()
		TeleportService:Teleport(game.PlaceId, Player)
	end)
end)

Section(WorldPage, "الأداء والبيئة")
Toggle(WorldPage, "إزالة الضباب", Cfg.NoFog, function(V) Cfg.NoFog = V end)
Toggle(WorldPage, "تثبيت الوقت", Cfg.TimeLock, function(V) Cfg.TimeLock = V end)
Slider(WorldPage, "الوقت", 0, 24, Cfg.TimeValue, function(V) Cfg.TimeValue = V end)
Toggle(WorldPage, "كشف الجدران (X-Ray)", Cfg.Xray, function(V)
	Cfg.Xray = V
	SetXray(V)
end)
Toggle(WorldPage, "فتح حدود الكاميرا", Cfg.Zoom, function(V) Cfg.Zoom = V end)
Button(WorldPage, "تخفيف الجرافيكس (FPS)", BoostFPS)

Section(WorldPage, "السيرفر")
Button(WorldPage, "تغيير السيرفر", ServerHop)
Button(WorldPage, "نسخ JobId", function()
	if typeof(setclipboard) == "function" then
		pcall(setclipboard, game.JobId)
	end
end)

--// الإعدادات
Section(SettingsPage, "اللغة")
do
	local LC = Card(SettingsPage, 0)
	LC.AutomaticSize = Enum.AutomaticSize.Y
	local Grid = New("Frame", {
		Size = UDim2.new(1, -16, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, LC)
	New("UIPadding", {
		PaddingTop = UDim.new(0,8), PaddingBottom = UDim.new(0,8),
		PaddingLeft = UDim.new(0,8), PaddingRight = UDim.new(0,8),
	}, LC)
	New("UIGridLayout", {
		CellSize = UDim2.new(.3333,-5,0,26),
		CellPadding = UDim2.fromOffset(7,7),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, Grid)

	local Chips = {}
	local function RefreshChips()
		for Code,B in pairs(Chips) do
			B.BackgroundColor3 = (Code == CurLang) and ACCENT or PANEL2
		end
	end

	for I,L in ipairs(LangList) do
		local B = New("TextButton", {
			LayoutOrder = I,
			BackgroundColor3 = PANEL2,
			Text = L[2],
			TextColor3 = TEXT,
			TextSize = 11,
			Font = FONT,
			TextTruncate = Enum.TextTruncate.AtEnd,
			AutoButtonColor = false,
			ZIndex = 3,
		}, Grid)
		Corner(B, 7)
		Stroke(B, ACCENT, 1, .6)
		Chips[L[1]] = B
		B.MouseButton1Click:Connect(function()
			SetLang(L[1])
			MarkDirty()
		end)
	end

	table.insert(LangHooks, RefreshChips)
	table.insert(ThemeHooks, RefreshChips)
	RefreshChips()
end

Section(SettingsPage, "اللون")
do
	local Presets = {
		Color3.fromRGB(255,35,55),  Color3.fromRGB(255,130,30), Color3.fromRGB(255,200,40),
		Color3.fromRGB(150,255,50), Color3.fromRGB(40,220,90),  Color3.fromRGB(30,230,190),
		Color3.fromRGB(40,200,255), Color3.fromRGB(60,110,255), Color3.fromRGB(150,80,255),
		Color3.fromRGB(230,60,230), Color3.fromRGB(255,100,170), Color3.fromRGB(235,235,245),
	}

	local RGB = {
		math.floor(ACCENT.R * 255 + .5),
		math.floor(ACCENT.G * 255 + .5),
		math.floor(ACCENT.B * 255 + .5),
	}
	local Setters = {}

	local function ApplyRGB()
		SetTheme(Color3.fromRGB(RGB[1], RGB[2], RGB[3]))
	end

	local PC = Card(SettingsPage, 0)
	PC.AutomaticSize = Enum.AutomaticSize.Y
	local PGrid = New("Frame", {
		Size = UDim2.new(1, -16, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, PC)
	New("UIPadding", {
		PaddingTop = UDim.new(0,8), PaddingBottom = UDim.new(0,8),
		PaddingLeft = UDim.new(0,8), PaddingRight = UDim.new(0,8),
	}, PC)
	New("UIGridLayout", {
		CellSize = UDim2.new(.1667,-6,0,28),
		CellPadding = UDim2.fromOffset(7,7),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, PGrid)

	TrackTheme = false -- ما نبي المربعات تتغير مع الثيم
	for I,C in ipairs(Presets) do
		local B = New("TextButton", {
			LayoutOrder = I,
			BackgroundColor3 = C,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 3,
		}, PGrid)
		Corner(B, 7)
		New("UIStroke", {Color = Color3.new(1,1,1), Thickness = 1, Transparency = .6}, B)
		B.MouseButton1Click:Connect(function()
			RGB[1] = math.floor(C.R * 255 + .5)
			RGB[2] = math.floor(C.G * 255 + .5)
			RGB[3] = math.floor(C.B * 255 + .5)
			for N = 1, 3 do
				if Setters[N] then Setters[N](RGB[N]) end
			end
			SetTheme(C)
			MarkDirty()
		end)
	end
	TrackTheme = true

	local _, SetR = Slider(SettingsPage, "أحمر", 0, 255, RGB[1], function(V) RGB[1] = V ApplyRGB() end)
	local _, SetG = Slider(SettingsPage, "أخضر", 0, 255, RGB[2], function(V) RGB[2] = V ApplyRGB() end)
	local _, SetB = Slider(SettingsPage, "أزرق", 0, 255, RGB[3], function(V) RGB[3] = V ApplyRGB() end)
	Setters[1], Setters[2], Setters[3] = SetR, SetG, SetB
end

Section(SettingsPage, "حفظ البيانات")
Toggle(SettingsPage, "حفظ تلقائي", SaveState.Auto, function(V)
	SaveState.Auto = V
end)

do
	local _, SaveBtn = Button(SettingsPage, "حفظ الآن")
	local _, DelBtn = Button(SettingsPage, "حذف البيانات المحفوظة")

	local function Feedback(B, OrigKey, DoneKey, Ok)
		B.Text = Ok and (Tr(DoneKey) .. " ✓") or "✗"
		task.delay(1.6, function()
			if B.Parent then B.Text = Tr(OrigKey) end
		end)
	end

	SaveBtn.MouseButton1Click:Connect(function()
		Feedback(SaveBtn, "حفظ الآن", "تم الحفظ", SaveNow())
	end)
	DelBtn.MouseButton1Click:Connect(function()
		Feedback(DelBtn, "حذف البيانات المحفوظة", "تم الحذف", DeleteSaved())
	end)
end

--// المعلومات
local DevCard = Card(InfoPage, 92)

local Avatar = New("ImageLabel", {
	AnchorPoint = Vector2.new(0,.5),
	Position = UDim2.new(0,14,.5,0),
	Size = UDim2.fromOffset(60,60),
	BackgroundColor3 = PANEL2,
	ZIndex = 2,
}, DevCard)
Corner(Avatar, "full")
Stroke(Avatar, ACCENT, 2, 0)

task.spawn(function()
	local Ok, ID = pcall(function()
		return Players:GetUserIdFromNameAsync("SJJ_ATRpzx")
	end)
	if Ok then
		local Ok2, Img = pcall(function()
			return Players:GetUserThumbnailAsync(ID, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if Ok2 and Avatar.Parent then
			Avatar.Image = Img
		end
	end
end)

New("TextLabel", {
	Position = UDim2.new(0,86,0,18),
	Size = UDim2.new(1,-96,0,22),
	BackgroundTransparency = 1,
	Text = "SJJ_ATRpzx",
	TextColor3 = TEXT,
	TextSize = 16,
	Font = FONT_BLACK,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 2,
}, DevCard)

New("TextLabel", {
	Position = UDim2.new(0,86,0,42),
	Size = UDim2.new(1,-96,0,18),
	BackgroundTransparency = 1,
	Text = "المطور  •  Storm Hub V7",
	TextColor3 = ACCENT_SOFT,
	TextSize = 11,
	Font = FONT,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 2,
}, DevCard)

Section(InfoPage, "اختصارات")
local KeyCard = Card(InfoPage, 40)
CardLabel(KeyCard, "إخفاء / إظهار الواجهة").Size = UDim2.new(.6,0,1,0)
local KeyTag = New("TextLabel", {
	AnchorPoint = Vector2.new(1,.5),
	Position = UDim2.new(1,-12,.5,0),
	Size = UDim2.fromOffset(78,24),
	BackgroundColor3 = ACCENT_DARK,
	Text = "RightShift",
	TextColor3 = TEXT,
	TextSize = 11,
	Font = FONT,
	ZIndex = 2,
}, KeyCard)
Corner(KeyTag, 7)

local FlyCard = Card(InfoPage, 40)
CardLabel(FlyCard, "طيران: أعلى / أسفل").Size = UDim2.new(.5,0,1,0)
local FlyTag = New("TextLabel", {
	AnchorPoint = Vector2.new(1,.5),
	Position = UDim2.new(1,-12,.5,0),
	Size = UDim2.fromOffset(78,24),
	BackgroundColor3 = ACCENT_DARK,
	Text = "Space / Ctrl",
	TextColor3 = TEXT,
	TextSize = 11,
	Font = FONT,
	ZIndex = 2,
}, FlyCard)
Corner(FlyTag, 7)

--==================================================
-- TABS
--==================================================

local TabButtons = {}

local CurPage = "aim"

local function ShowPage(Id)
	if CurPage ~= Id then PlaySFX("Spark", .25, 1.1) end
	CurPage = Id
	for K,P in pairs(Pages) do
		P.Visible = (K == Id)
	end
	for K,T in pairs(TabButtons) do
		local Active = (K == Id)
		Tween(T.Button, .2, {BackgroundTransparency = Active and .25 or 1})
		Tween(T.Bar, .2, {BackgroundTransparency = Active and 0 or 1})
		Tween(T.Label, .2, {TextColor3 = Active and TEXT or MUTED})
		Tween(T.Diamond, .2, {BackgroundColor3 = Active and ACCENT or MUTED, BackgroundTransparency = Active and 0 or .5})
		Tween(T.Glow, .2, {Transparency = Active and .5 or 1})
	end
end

local function MakeTab(Id, Text, Order)
	local B = New("TextButton", {
		Size = UDim2.new(1,0,0,32),
		BackgroundColor3 = ACCENT_DARK,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = Order,
		ZIndex = 2,
	}, TabList)
	Corner(B, 9)
	New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, .8),
		}),
	}, B)

	local Dm = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.new(0,16,.5,0),
		Size = UDim2.fromOffset(6,6),
		Rotation = 45,
		BackgroundColor3 = MUTED,
		BackgroundTransparency = .5,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, B)
	local DmGlow = Stroke(Dm, ACCENT, 5, 1)

	local Bar = New("Frame", {
		AnchorPoint = Vector2.new(0,.5),
		Position = UDim2.new(0,0,.5,0),
		Size = UDim2.fromOffset(3,18),
		BackgroundColor3 = ACCENT,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, B)
	Corner(Bar, "full")

	local L = New("TextLabel", {
		Position = UDim2.new(0,28,0,0),
		Size = UDim2.new(1,-30,1,0),
		BackgroundTransparency = 1,
		Text = Text,
		TextColor3 = MUTED,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextSize = 12,
		Font = FONT,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	}, B)

	TabButtons[Id] = {Button = B, Bar = Bar, Label = L, Diamond = Dm, Glow = DmGlow}
	B.MouseButton1Click:Connect(function() ShowPage(Id) end)
end

MakeTab("aim", "التصويب", 1)
MakeTab("esp", "الرؤية", 2)
MakeTab("player", "اللاعب", 3)
MakeTab("world", "العالم", 4)
MakeTab("settings", "الإعدادات", 5)
MakeTab("info", "المعلومات", 6)

ShowPage("aim")
table.insert(ThemeHooks, function() ShowPage(CurPage) end)

--==================================================
-- فتح / إخفاء / إغلاق
--==================================================

local MainOpen = true

-- الزر العائم (اختصار فتح الواجهة): شارة دائرية متعددة الطبقات
local Bubble = New("TextButton", {
	Name = "Bubble",
	AnchorPoint = Vector2.new(.5,.5),
	Position = UDim2.new(0,46,.5,0),
	Size = UDim2.fromOffset(64,64),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
	Visible = false,
	ZIndex = 10,
}, Gui)

-- هالة خارجية ناعمة (توهج)
local BubbleHalo = New("Frame", {
	AnchorPoint = Vector2.new(.5,.5),
	Position = UDim2.fromScale(.5,.5),
	Size = UDim2.fromOffset(84,84),
	BackgroundColor3 = ACCENT,
	BackgroundTransparency = .78,
	BorderSizePixel = 0,
	ZIndex = 9,
}, Bubble)
Corner(BubbleHalo, "full")
Pulse(BubbleHalo, {BackgroundTransparency = .68, Size = UDim2.fromOffset(90,90)}, {BackgroundTransparency = .82, Size = UDim2.fromOffset(80,80)}, 1.1, function() return Bubble.Parent ~= nil end)

-- حلقة خارجية تدور ببطء (أسنان صغيرة)
local BubbleRing = New("Frame", {
	AnchorPoint = Vector2.new(.5,.5),
	Position = UDim2.fromScale(.5,.5),
	Size = UDim2.fromOffset(64,64),
	BackgroundTransparency = 1,
	ZIndex = 10,
}, Bubble)
for I = 0, 15 do
	local A = math.rad(I * 22.5)
	New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.new(.5, math.cos(A) * 31, .5, math.sin(A) * 31),
		Size = UDim2.fromOffset(1.6, (I % 4 == 0) and 7 or 4),
		Rotation = math.deg(A) + 90,
		BackgroundColor3 = ACCENT,
		BackgroundTransparency = (I % 4 == 0) and .15 or .55,
		BorderSizePixel = 0,
		ZIndex = 10,
	}, BubbleRing)
end

-- القرص الزجاجي الرئيسي
local BubbleDisc = New("Frame", {
	AnchorPoint = Vector2.new(.5,.5),
	Position = UDim2.fromScale(.5,.5),
	Size = UDim2.fromOffset(54,54),
	BackgroundColor3 = Color3.fromRGB(16,5,8),
	BorderSizePixel = 0,
	ZIndex = 11,
}, Bubble)
Corner(BubbleDisc, "full")
New("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(30,9,14), Color3.fromRGB(8,2,4)),
	Rotation = 90,
}, BubbleDisc)
Stroke(BubbleDisc, ACCENT, 1.5, .2)
local BubbleGlow = Stroke(BubbleDisc, ACCENT, 7, .55)

-- شعاع لمعان علوي (زجاجي)
local BubbleShine = New("Frame", {
	AnchorPoint = Vector2.new(.5,0),
	Position = UDim2.new(.5,0,0,4),
	Size = UDim2.new(.6,0,0,16),
	BackgroundColor3 = Color3.new(1,1,1),
	BackgroundTransparency = .82,
	BorderSizePixel = 0,
	ZIndex = 12,
}, BubbleDisc)
Corner(BubbleShine, "full")

local BubbleSymbol = BuildJesterSkull(BubbleDisc, 42, UDim2.fromScale(.5,.5), 0, 12)

-- نبضة توهج عند الضغط
local function PulseBubble()
	local P = New("Frame", {
		AnchorPoint = Vector2.new(.5,.5),
		Position = UDim2.fromScale(.5,.5),
		Size = UDim2.fromOffset(54,54),
		BackgroundTransparency = 1,
		ZIndex = 9,
	}, Bubble)
	Corner(P, "full")
	local S = Stroke(P, ACCENT_SOFT, 4, 0)
	Tween(P, .45, {Size = UDim2.fromOffset(100,100)}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	Tween(S, .45, {Transparency = 1, Thickness = .5})
	Debris:AddItem(P, .5)
end

-- وميض مخيف عرضي على الجمجمة (مثل ضوء يرتجف)
task.spawn(function()
	while Alive do
		task.wait(math.random(35, 65) / 10)
		if Bubble.Visible then
			for _ = 1, 2 do
				Tween(BubbleGlow, .05, {Transparency = .1, Thickness = 10})
				task.wait(.06)
				Tween(BubbleGlow, .12, {Transparency = .55, Thickness = 7})
				task.wait(.12)
			end
		end
	end
end)

local function ShowMain()
	if MainOpen then return end
	MainOpen = true
	PulseBubble()
	PlaySFX("Surge", .35, 1.1)
	Bubble.Visible = false
	Main.Visible = true
	Tween(Scale, .35, {Scale = Fit()}, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

local function HideMain()
	if not MainOpen then return end
	MainOpen = false
	PlaySFX("Spark", .3, .8)
	Tween(Scale, .25, {Scale = .01}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(.27, function()
		if not MainOpen then
			Main.Visible = false
			Bubble.Visible = true
			PulseBubble()
			PlaySFX("Zap", .4, 1.15)
		end
	end)
end

MakeDraggable(Bubble, Bubble, nil, ShowMain)
MiniBtn.MouseButton1Click:Connect(HideMain)

Bind(Camera:GetPropertyChangedSignal("ViewportSize"), function()
	if MainOpen then
		Scale.Scale = Fit()
	end
end)

--// نافذة تأكيد الإغلاق
local Confirm = New("Frame", {
	Size = UDim2.fromScale(1,1),
	BackgroundColor3 = Color3.new(0,0,0),
	BackgroundTransparency = .45,
	BorderSizePixel = 0,
	Active = true,
	Visible = false,
	ZIndex = 30,
}, Main)

local ConfirmCard = New("Frame", {
	AnchorPoint = Vector2.new(.5,.5),
	Position = UDim2.fromScale(.5,.5),
	Size = UDim2.fromOffset(250,122),
	BackgroundColor3 = BG,
	BorderSizePixel = 0,
	ZIndex = 31,
}, Confirm)
Corner(ConfirmCard, 12)
Stroke(ConfirmCard, ACCENT, 2, 0)
local ConfirmScale = New("UIScale", {Scale = .01}, ConfirmCard)

New("TextLabel", {
	Position = UDim2.new(0,0,0,12),
	Size = UDim2.new(1,0,0,24),
	BackgroundTransparency = 1,
	Text = "إغلاق Storm Hub؟",
	TextColor3 = TEXT,
	TextSize = 15,
	Font = FONT_BLACK,
	ZIndex = 32,
}, ConfirmCard)

New("TextLabel", {
	Position = UDim2.new(0,0,0,36),
	Size = UDim2.new(1,0,0,18),
	BackgroundTransparency = 1,
	Text = "سيتم إيقاف كل الميزات",
	TextColor3 = MUTED,
	TextSize = 11,
	Font = FONT,
	ZIndex = 32,
}, ConfirmCard)

local YesBtn = New("TextButton", {
	Position = UDim2.new(0,18,1,-48),
	Size = UDim2.new(.5,-24,0,34),
	BackgroundColor3 = ACCENT,
	Text = "إغلاق",
	TextColor3 = Color3.new(1,1,1),
	TextSize = 13,
	Font = FONT,
	AutoButtonColor = false,
	ZIndex = 32,
}, ConfirmCard)
Corner(YesBtn, 9)

local NoBtn = New("TextButton", {
	AnchorPoint = Vector2.new(1,0),
	Position = UDim2.new(1,-18,1,-48),
	Size = UDim2.new(.5,-24,0,34),
	BackgroundColor3 = PANEL2,
	Text = "إلغاء",
	TextColor3 = TEXT,
	TextSize = 13,
	Font = FONT,
	AutoButtonColor = false,
	ZIndex = 32,
}, ConfirmCard)
Corner(NoBtn, 9)
Stroke(NoBtn, ACCENT, 1, .5)

local function OpenConfirm()
	Confirm.Visible = true
	ConfirmScale.Scale = .01
	Tween(ConfirmScale, .3, {Scale = 1}, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

local function CloseConfirm()
	Tween(ConfirmScale, .2, {Scale = .01}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(.21, function()
		Confirm.Visible = false
	end)
end

local Unloaded = false

local function Unload()
	if Unloaded then return end
	Unloaded = true
	Alive = false
	if SaveState.Auto and Dirty then SaveNow() end

	for K,V in pairs(Cfg) do
		if type(V) == "boolean" then Cfg[K] = false end
	end
	Shared.Enabled = false
	pcall(function() workspace.CurrentCamera.CameraType = Enum.CameraType.Custom end)
	HitboxStep()
	ApplyMovement()
	FlyStep(0)
	WorldStep()
	ExtraStep(0)
	SetXray(false)
	ESPDisableAll()

	for _,C in ipairs(Conns) do
		C:Disconnect()
	end
	pcall(function()
		RunService:UnbindFromRenderStep("StormHub_Aim")
	end)

	Gui:Destroy()
end

CloseBtn.MouseButton1Click:Connect(OpenConfirm)
NoBtn.MouseButton1Click:Connect(CloseConfirm)

YesBtn.MouseButton1Click:Connect(function()
	Confirm.Visible = false
	Tween(Scale, .4, {Scale = .01}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.wait(.45)
	Unload()
end)

Button(InfoPage, "إلغاء تحميل السكربت", OpenConfirm)

--==================================================
-- MAIN LOOP + مفتاح الإخفاء
--==================================================

local FPSFrames, FPSTime = 0, 0

Bind(RunService.RenderStepped, function(dt)
	pcall(ApplyMovement)
	pcall(FlyStep, dt)
	pcall(WorldStep)
	pcall(ESPUpdate, dt)
	pcall(ExtraStep, dt)
	pcall(HitboxStep)
	pcall(UpdateWindowFX, dt)

	MainGrad.Rotation = (MainGrad.Rotation + dt * 60) % 360
	BGSymbol.Rotation = (BGSymbol.Rotation + dt * 25) % 360
	HeaderLogo.Rotation = (HeaderLogo.Rotation - dt * 40) % 360
	BubbleSymbol.Rotation = math.sin(os.clock() * 1.7) * 16
	BubbleRing.Rotation = (BubbleRing.Rotation - dt * 14) % 360

	FPSFrames += 1
	FPSTime += dt
	if FPSTime >= .5 then
		FPSLabel.Text = math.floor(FPSFrames / FPSTime + .5) .. " FPS"
		FPSFrames, FPSTime = 0, 0
	end
end)

Bind(UIS.InputBegan, function(Input, Processed)
	if Processed then return end
	if Input.KeyCode == Enum.KeyCode.RightShift then
		if MainOpen then HideMain() else ShowMain() end
	end
end)

--==================================================
-- ENTRANCE
--==================================================

RefreshFOV()
if Cfg.ESP then ESPEnableAll() end
if Cfg.Xray then SetXray(true) end
SetLang(CurLang)

task.spawn(function()
	while Alive do
		task.wait(4)
		if Alive and Dirty and SaveState.Auto then
			SaveNow()
		end
	end
end)

Scale.Scale = .01
Tween(Scale, .55, {Scale = Fit()}, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

print("Storm Hub V7 loaded | SJJ_ATRpzx")

end

BuildMainUI()
