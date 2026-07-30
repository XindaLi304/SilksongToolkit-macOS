using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Reflection;
using BepInEx;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace SilksongTrainer.BossPractice
{
    [BepInPlugin(
        "local.xindali.silksongtrainer.boss-practice",
        "Silksong Trainer Boss Practice Bridge",
        "1.2.0")]
    public sealed class BossPracticeBridge : BaseUnityPlugin
    {
        private const string RequestFileName =
            "local.xindali.silksongtrainer.boss-practice.request";
        private const string StatusFileName =
            "local.xindali.silksongtrainer.boss-practice.status";
        private static readonly string[] PracticeBosses =
        {
            "Bell Beast", "Fourth Chorus", "Double Conchfly", "Fire Lace",
            "Last Judge", "Moorwing", "Moss Mother", "Moss Mother 2",
            "Phantom", "Savage Beastfly", "Sister Splinter", "Skull Tyrant",
            "Widow", "Broodmother", "Cogwork Dancers", "Chef Lugoli",
            "Father of Flame", "First Sinner", "Signis & Gron",
            "Garmond and Zaza", "Grandmother", "Groal", "Flower Lace",
            "Single Conchfly", "Savage Beastfly 2", "Second Sentinel",
            "Shakra", "Unravelled", "Trobbio", "Voltvyrm", "Zango",
            "Bell Eater", "Clover Dancer", "Crawfather", "Khann", "Gurr",
            "Lost Garmond", "Lost Lace", "Nyleth", "Palestag", "Pinstress",
            "Seth", "Kramelita", "Tormented Trobbio", "Watcher"
        };

        private string _requestPath;
        private string _statusPath;
        private string _requestId;
        private string _bossName;
        private int _saveSlot;
        private bool _useEnglish;
        private bool _loadIssued;
        private float _nextPollTime;
        private float _loadRetryTime;
        private float _gameplayReadySince = -1f;
        private bool _continuousSession;
        private bool _lastKnownActive;
        private bool _waitingForPicker;
        private float _pickerGameplayReadySince = -1f;
        private bool _showPicker;
        private Vector2 _pickerScroll;
        private bool _pausedByPicker;
        private int _selectedBossIndex;
        private float _timeScaleBeforePicker = 1f;
        private bool _cursorVisibleBeforePicker;
        private CursorLockMode _cursorLockBeforePicker;
        private string _returnSceneName;

        private void Awake()
        {
            _requestPath = Path.Combine(Paths.ConfigPath, RequestFileName);
            _statusPath = Path.Combine(Paths.ConfigPath, StatusFileName);
            WriteStatus("idle", "桥接插件已载入，正在等待训练请求。");
        }

        private void Update()
        {
            HandlePickerHotkey();
            HandlePickerNavigation();

            if (Time.realtimeSinceStartup < _nextPollTime)
            {
                return;
            }
            _nextPollTime = Time.realtimeSinceStartup + 0.5f;
            MonitorContinuousSession();

            if (!File.Exists(_requestPath))
            {
                return;
            }

            PracticeRequest request;
            string error;
            if (!TryReadRequest(out request, out error))
            {
                WriteStatus("error", error);
                return;
            }

            if (!String.Equals(_requestId, request.Id, StringComparison.Ordinal))
            {
                _requestId = request.Id;
                _bossName = request.Boss;
                _saveSlot = request.SaveSlot;
                _useEnglish = String.Equals(
                    request.Language,
                    "en",
                    StringComparison.OrdinalIgnoreCase);
                _loadIssued = false;
                _loadRetryTime = 0f;
                _gameplayReadySince = -1f;
                WriteStatus(
                    "waiting",
                    T(
                        "已收到训练请求，正在载入存档并等待角色可控制。",
                        "Practice request received. Loading the save and waiting for player control."));
            }

            if (IsGameplayReady())
            {
                if (_gameplayReadySince < 0f)
                {
                    _gameplayReadySince = Time.realtimeSinceStartup;
                }
                if (Time.realtimeSinceStartup - _gameplayReadySince >= 1f)
                {
                    TryStartBossPractice();
                }
                return;
            }
            _gameplayReadySince = -1f;

            if (_saveSlot > 0 && !_loadIssued &&
                Time.realtimeSinceStartup >= _loadRetryTime)
            {
                TryAutoLoadSave();
            }
        }

        private void HandlePickerNavigation()
        {
            if (!_showPicker)
            {
                return;
            }
            if (WasMenuActionPressed("MenuCancel"))
            {
                HidePicker();
                return;
            }

            int previous = _selectedBossIndex;
            if (WasMenuActionPressed("Up"))
            {
                _selectedBossIndex = Math.Max(0, _selectedBossIndex - 2);
            }
            else if (WasMenuActionPressed("Down"))
            {
                _selectedBossIndex = Math.Min(
                    PracticeBosses.Length - 1,
                    _selectedBossIndex + 2);
            }
            else if (WasMenuActionPressed("Left"))
            {
                _selectedBossIndex = Math.Max(0, _selectedBossIndex - 1);
            }
            else if (WasMenuActionPressed("Right"))
            {
                _selectedBossIndex = Math.Min(
                    PracticeBosses.Length - 1,
                    _selectedBossIndex + 1);
            }
            else if (WasMenuActionPressed("Jump") ||
                     WasMenuActionPressed("MenuSubmit"))
            {
                SelectNextBoss(PracticeBosses[_selectedBossIndex]);
                return;
            }

            if (previous != _selectedBossIndex)
            {
                float selectedRow = _selectedBossIndex / 2;
                _pickerScroll.y = Mathf.Max(0f, selectedRow * 34f - 180f);
            }
        }

        private bool WasMenuActionPressed(string actionName)
        {
            Type gameManagerType = Type.GetType("GameManager, Assembly-CSharp");
            object gameManager = GetStaticMember(gameManagerType, "instance");
            object inputHandler = GetInstanceMember(gameManager, "inputHandler");
            object inputActions = GetInstanceMember(inputHandler, "inputActions");
            object action = GetInstanceMember(inputActions, actionName);
            if (action == null)
            {
                return false;
            }
            PropertyInfo wasPressed = action.GetType().GetProperty(
                "WasPressed",
                BindingFlags.Instance | BindingFlags.Public |
                BindingFlags.NonPublic);
            if (wasPressed == null ||
                !Convert.ToBoolean(
                    wasPressed.GetValue(action, null),
                    CultureInfo.InvariantCulture))
            {
                return false;
            }
            MethodInfo clearInputState = action.GetType().GetMethod(
                "ClearInputState",
                BindingFlags.Instance | BindingFlags.Public |
                BindingFlags.NonPublic,
                null,
                Type.EmptyTypes,
                null);
            if (clearInputState != null)
            {
                clearInputState.Invoke(action, null);
            }
            return true;
        }

        private void HandlePickerHotkey()
        {
            if (!Input.GetKeyDown(KeyCode.F7) || !_continuousSession)
            {
                return;
            }
            if (_showPicker)
            {
                HidePicker();
                return;
            }
            bool active;
            if (TryGetControllerActive(out active) && !active &&
                IsGameplayReady())
            {
                ShowPicker();
            }
        }

        private void MonitorContinuousSession()
        {
            if (!_continuousSession)
            {
                return;
            }

            bool active;
            if (!TryGetControllerActive(out active))
            {
                return;
            }
            if (active)
            {
                _lastKnownActive = true;
                _waitingForPicker = false;
                _pickerGameplayReadySince = -1f;
                if (_showPicker)
                {
                    HidePicker();
                }
                return;
            }

            if (_lastKnownActive)
            {
                _lastKnownActive = false;
                _waitingForPicker = true;
                _pickerGameplayReadySince = -1f;
                WriteStatus(
                    "returning",
                    "本场训练已结束，正在等待角色返回后打开下一场菜单。");
            }
            if (!_waitingForPicker)
            {
                return;
            }
            if (!String.IsNullOrEmpty(_returnSceneName) &&
                !String.Equals(
                    SceneManager.GetActiveScene().name,
                    _returnSceneName,
                    StringComparison.Ordinal))
            {
                _pickerGameplayReadySince = -1f;
                return;
            }
            if (!IsGameplayReady())
            {
                _pickerGameplayReadySince = -1f;
                return;
            }
            if (_pickerGameplayReadySince < 0f)
            {
                _pickerGameplayReadySince = Time.realtimeSinceStartup;
                return;
            }
            if (Time.realtimeSinceStartup - _pickerGameplayReadySince < 1.5f)
            {
                return;
            }

            _waitingForPicker = false;
            _pickerGameplayReadySince = -1f;
            ShowPicker();
                WriteStatus(
                    "selecting",
                    T(
                        "本场训练已结束；请选择下一场 Boss，或按 F7 暂时关闭菜单。",
                        "This practice fight is over. Choose the next Boss, or press F7 to hide the menu."));
        }

        private bool TryReadRequest(out PracticeRequest request, out string error)
        {
            request = new PracticeRequest();
            error = null;
            try
            {
                foreach (string rawLine in File.ReadAllLines(_requestPath))
                {
                    int separator = rawLine.IndexOf('=');
                    if (separator <= 0)
                    {
                        continue;
                    }
                    string key = rawLine.Substring(0, separator).Trim();
                    string value = rawLine.Substring(separator + 1).Trim();
                    if (key == "request_id")
                    {
                        request.Id = value;
                    }
                    else if (key == "boss")
                    {
                        request.Boss = value;
                    }
                    else if (key == "slot")
                    {
                        Int32.TryParse(
                            value,
                            NumberStyles.Integer,
                            CultureInfo.InvariantCulture,
                            out request.SaveSlot);
                    }
                    else if (key == "language")
                    {
                        request.Language = value;
                    }
                }
            }
            catch (Exception exception)
            {
                error = "读取训练请求失败：" + exception.Message;
                return false;
            }

            if (String.IsNullOrEmpty(request.Id) ||
                String.IsNullOrEmpty(request.Boss))
            {
                error = "训练请求缺少 request_id 或 boss。";
                return false;
            }
            return true;
        }

        private void TryAutoLoadSave()
        {
            Type gameManagerType = Type.GetType("GameManager, Assembly-CSharp");
            object gameManager = GetStaticMember(gameManagerType, "instance");
            if (gameManager == null)
            {
                return;
            }

            MethodInfo isMenuScene = gameManagerType.GetMethod(
                "IsMenuScene",
                BindingFlags.Instance | BindingFlags.Public,
                null,
                Type.EmptyTypes,
                null);
            if (isMenuScene == null || !Convert.ToBoolean(isMenuScene.Invoke(
                    gameManager,
                    null),
                    CultureInfo.InvariantCulture))
            {
                return;
            }

            // Give the title scene and the platform save store time to finish
            // initialization. If the first attempt fails, the user can still
            // select the requested slot manually.
            if (Time.realtimeSinceStartup < 5f)
            {
                return;
            }

            MethodInfo loadGame = gameManagerType.GetMethod(
                "LoadGameFromUI",
                BindingFlags.Instance | BindingFlags.Public,
                null,
                new[] { typeof(int) },
                null);
            if (loadGame == null)
            {
                WriteStatus(
                    "waiting",
                    "无法自动选择存档，请在游戏中手动载入目标存档。");
                _loadIssued = true;
                return;
            }

            try
            {
                _loadIssued = true;
                loadGame.Invoke(gameManager, new object[] { _saveSlot });
                WriteStatus(
                    "loading",
                    "正在自动载入 user" + _saveSlot.ToString(
                        CultureInfo.InvariantCulture) + ".dat。");
            }
            catch (Exception exception)
            {
                _loadIssued = false;
                _loadRetryTime = Time.realtimeSinceStartup + 5f;
                WriteStatus(
                    "waiting",
                    "自动载入暂未就绪，可手动选择存档：" +
                    Unwrap(exception).Message);
            }
        }

        private bool IsGameplayReady()
        {
            Type heroType = Type.GetType("HeroController, Assembly-CSharp");
            object hero = GetStaticMember(heroType, "instance");
            if (hero == null)
            {
                return false;
            }
            FieldInfo heroInPosition = heroType.GetField(
                "isHeroInPosition",
                BindingFlags.Instance | BindingFlags.Public |
                BindingFlags.NonPublic);
            if (heroInPosition != null &&
                !Convert.ToBoolean(heroInPosition.GetValue(hero),
                                   CultureInfo.InvariantCulture))
            {
                return false;
            }

            Type controllerType = Type.GetType(
                "PantheonOfPharloom.BossRushController, PantheonOfPharloom");
            if (controllerType == null)
            {
                return false;
            }
            FieldInfo instanceField = controllerType.GetField(
                "Instance",
                BindingFlags.Static | BindingFlags.Public |
                BindingFlags.NonPublic);
            return instanceField != null && instanceField.GetValue(null) != null;
        }

        private void TryStartBossPractice()
        {
            try
            {
                bool active;
                if (TryGetControllerActive(out active) && active)
                {
                    WriteStatus("active", "独立 Boss 训练已经在运行。");
                    ConsumeRequest();
                    return;
                }

                StartBossPractice(_bossName);
                ConsumeRequest();
            }
            catch (Exception exception)
            {
                Exception cause = Unwrap(exception);
                WriteStatus(
                    "error",
                    "无法启动“" + _bossName + "”：" + cause.Message);
                Logger.LogError(cause);
                MoveFailedRequest();
            }
        }

        private void StartBossPractice(string bossName)
        {
            Type controllerType = Type.GetType(
                "PantheonOfPharloom.BossRushController, PantheonOfPharloom",
                true);
            Type listsType = Type.GetType(
                "PantheonOfPharloom.BossLists, PantheonOfPharloom",
                true);
            MethodInfo getEncounter = listsType.GetMethod(
                "GetEncounterByName",
                BindingFlags.Static | BindingFlags.NonPublic);
            if (getEncounter == null)
            {
                throw new MissingMethodException(
                    "PantheonOfPharloom.BossLists.GetEncounterByName");
            }
            object encounter = getEncounter.Invoke(
                null,
                new object[] { bossName, false });
            if (encounter == null)
            {
                throw new InvalidOperationException(
                    "训练模块没有找到 Boss：" + bossName);
            }

            Type encounterType = encounter.GetType();
            Type listType = typeof(List<>).MakeGenericType(encounterType);
            IList sequence = (IList)Activator.CreateInstance(listType);
            sequence.Add(encounter);

            MethodInfo setup = controllerType.GetMethod(
                "SetupNewSequence",
                BindingFlags.Static | BindingFlags.Public);
            if (setup == null)
            {
                throw new MissingMethodException(
                    "PantheonOfPharloom.BossRushController.SetupNewSequence");
            }

            // Match Pantheon's own UI: start immediately and record temporary
            // state so it can be restored after each individual encounter.
            _returnSceneName = SceneManager.GetActiveScene().name;
            setup.Invoke(
                null,
                new object[] { sequence, true, true, null, null });
            _bossName = bossName;
            _continuousSession = true;
            _lastKnownActive = true;
            _waitingForPicker = false;
            _pickerGameplayReadySince = -1f;
            WriteStatus(
                "active",
                "正在进入独立战斗：" + bossName +
                "。结束后会自动打开下一场菜单，F7 可随时重新打开。");
        }

        private bool TryGetControllerActive(out bool active)
        {
            active = false;
            Type controllerType = Type.GetType(
                "PantheonOfPharloom.BossRushController, PantheonOfPharloom");
            if (controllerType == null)
            {
                return false;
            }
            FieldInfo instanceField = controllerType.GetField(
                "Instance",
                BindingFlags.Static | BindingFlags.Public |
                BindingFlags.NonPublic);
            object controller = instanceField == null
                ? null : instanceField.GetValue(null);
            PropertyInfo isActiveProperty = controllerType.GetProperty(
                "IsActive",
                BindingFlags.Instance | BindingFlags.Public);
            if (controller == null || isActiveProperty == null)
            {
                return false;
            }
            active = Convert.ToBoolean(
                isActiveProperty.GetValue(controller, null),
                CultureInfo.InvariantCulture);
            return true;
        }

        private void ShowPicker()
        {
            if (_showPicker)
            {
                return;
            }
            _showPicker = true;
            _pickerScroll = Vector2.zero;
            _selectedBossIndex = Math.Max(
                0,
                Array.IndexOf(PracticeBosses, _bossName));
            _timeScaleBeforePicker = Time.timeScale;
            _cursorVisibleBeforePicker = Cursor.visible;
            _cursorLockBeforePicker = Cursor.lockState;
            _pausedByPicker = Time.timeScale > 0f;
            if (_pausedByPicker)
            {
                Time.timeScale = 0f;
            }
            Cursor.visible = true;
            Cursor.lockState = CursorLockMode.None;
        }

        private void HidePicker()
        {
            if (!_showPicker)
            {
                return;
            }
            _showPicker = false;
            if (_pausedByPicker)
            {
                Time.timeScale = _timeScaleBeforePicker;
                _pausedByPicker = false;
            }
            Cursor.visible = _cursorVisibleBeforePicker;
            Cursor.lockState = _cursorLockBeforePicker;
        }

        private void SelectNextBoss(string bossName)
        {
            HidePicker();
            try
            {
                bool active;
                if (!TryGetControllerActive(out active) || active)
                {
                    throw new InvalidOperationException(
                        "上一场战斗尚未完全结束，请稍后按 F7 重试。");
                }
                StartBossPractice(bossName);
            }
            catch (Exception exception)
            {
                Exception cause = Unwrap(exception);
                Logger.LogError(cause);
                WriteStatus(
                    "error",
                    "无法切换到“" + bossName + "”：" + cause.Message);
                ShowPicker();
            }
        }

        private void EndContinuousSession()
        {
            HidePicker();
            _continuousSession = false;
            _lastKnownActive = false;
            _waitingForPicker = false;
            _pickerGameplayReadySince = -1f;
            WriteStatus(
                "idle",
                "连续 Boss 训练已结束；游戏可以继续正常游玩。");
        }

        private void OnGUI()
        {
            if (!_showPicker)
            {
                return;
            }

            GUI.depth = -1000;
            Color oldColor = GUI.color;
            GUI.color = new Color(0f, 0f, 0f, 0.72f);
            GUI.DrawTexture(
                new Rect(0f, 0f, Screen.width, Screen.height),
                Texture2D.whiteTexture);
            GUI.color = oldColor;

            float width = Mathf.Min(760f, Screen.width - 40f);
            float height = Mathf.Min(720f, Screen.height - 40f);
            Rect panel = new Rect(
                (Screen.width - width) * 0.5f,
                (Screen.height - height) * 0.5f,
                width,
                height);
            GUILayout.BeginArea(panel, GUI.skin.window);
            GUILayout.Label(
                T("连续 Boss 训练", "Continuous Boss Practice"),
                GUI.skin.box,
                GUILayout.Height(34f));
            GUILayout.Label(
                T(
                    "选择下一场；无需退出游戏。F7 可暂时关闭或重新打开菜单。",
                    "Choose the next fight without quitting the game. Press F7 to hide or reopen this menu."));

            if (!String.IsNullOrEmpty(_bossName) &&
                GUILayout.Button(
                    T("重新挑战：", "Retry: ") + _bossName,
                    GUILayout.Height(34f)))
            {
                string selected = _bossName;
                GUILayout.EndArea();
                SelectNextBoss(selected);
                return;
            }

            _pickerScroll = GUILayout.BeginScrollView(_pickerScroll);
            for (int index = 0; index < PracticeBosses.Length; index += 2)
            {
                GUILayout.BeginHorizontal();
                if (GUILayout.Button(
                        (_selectedBossIndex == index ? "▶ " : "") +
                        PracticeBosses[index],
                        GUILayout.Height(30f)))
                {
                    string selected = PracticeBosses[index];
                    GUILayout.EndHorizontal();
                    GUILayout.EndScrollView();
                    GUILayout.EndArea();
                    SelectNextBoss(selected);
                    return;
                }
                if (index + 1 < PracticeBosses.Length &&
                    GUILayout.Button(
                        (_selectedBossIndex == index + 1 ? "▶ " : "") +
                        PracticeBosses[index + 1],
                        GUILayout.Height(30f)))
                {
                    string selected = PracticeBosses[index + 1];
                    GUILayout.EndHorizontal();
                    GUILayout.EndScrollView();
                    GUILayout.EndArea();
                    SelectNextBoss(selected);
                    return;
                }
                GUILayout.EndHorizontal();
            }
            GUILayout.EndScrollView();
            GUILayout.BeginHorizontal();
            if (GUILayout.Button(
                    T("关闭菜单（F7）", "Close Menu (F7)"),
                    GUILayout.Height(32f)))
            {
                GUILayout.EndHorizontal();
                GUILayout.EndArea();
                HidePicker();
                return;
            }
            if (GUILayout.Button(
                    T("结束连续训练", "End Continuous Practice"),
                    GUILayout.Height(32f)))
            {
                GUILayout.EndHorizontal();
                GUILayout.EndArea();
                EndContinuousSession();
                return;
            }
            GUILayout.EndHorizontal();
            GUILayout.EndArea();
        }

        private string T(string simplifiedChinese, string english)
        {
            return _useEnglish ? english : simplifiedChinese;
        }

        private static object GetStaticMember(Type type, string name)
        {
            if (type == null)
            {
                return null;
            }
            PropertyInfo property = type.GetProperty(
                name,
                BindingFlags.Static | BindingFlags.Public |
                BindingFlags.NonPublic);
            if (property != null)
            {
                return property.GetValue(null, null);
            }
            FieldInfo field = type.GetField(
                name,
                BindingFlags.Static | BindingFlags.Public |
                BindingFlags.NonPublic);
            return field == null ? null : field.GetValue(null);
        }

        private static object GetInstanceMember(object instance, string name)
        {
            if (instance == null)
            {
                return null;
            }
            Type type = instance.GetType();
            PropertyInfo property = type.GetProperty(
                name,
                BindingFlags.Instance | BindingFlags.Public |
                BindingFlags.NonPublic);
            if (property != null)
            {
                return property.GetValue(instance, null);
            }
            FieldInfo field = type.GetField(
                name,
                BindingFlags.Instance | BindingFlags.Public |
                BindingFlags.NonPublic);
            return field == null ? null : field.GetValue(instance);
        }

        private static Exception Unwrap(Exception exception)
        {
            TargetInvocationException invocation =
                exception as TargetInvocationException;
            return invocation != null && invocation.InnerException != null
                ? invocation.InnerException : exception;
        }

        private void ConsumeRequest()
        {
            try
            {
                File.Delete(_requestPath);
            }
            catch (Exception exception)
            {
                Logger.LogWarning(
                    "Could not remove consumed boss-practice request: " +
                    exception.Message);
            }
        }

        private void MoveFailedRequest()
        {
            try
            {
                string failedPath = _requestPath + ".failed";
                if (File.Exists(failedPath))
                {
                    File.Delete(failedPath);
                }
                File.Move(_requestPath, failedPath);
            }
            catch (Exception exception)
            {
                Logger.LogWarning(
                    "Could not preserve failed boss-practice request: " +
                    exception.Message);
            }
        }

        private void WriteStatus(string state, string message)
        {
            try
            {
                File.WriteAllText(
                    _statusPath,
                    "state=" + state + Environment.NewLine +
                    "message=" + message + Environment.NewLine);
            }
            catch (Exception exception)
            {
                Logger.LogWarning(
                    "Could not write boss-practice status: " +
                    exception.Message);
            }
        }

        private void OnDestroy()
        {
            HidePicker();
        }

        private sealed class PracticeRequest
        {
            public string Id;
            public string Boss;
            public int SaveSlot;
            public string Language;
        }
    }
}
