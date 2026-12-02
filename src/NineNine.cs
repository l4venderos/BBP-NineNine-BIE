using System;
using System.Collections.Generic;
using System.Globalization;
using System.Reflection;
using System.Reflection.Emit;
using BepInEx;
using BepInEx.Configuration;
using BepInEx.Logging;
using HarmonyLib;

namespace BBPNineNine
{
    [BepInPlugin("local.bbp.nineninedate", "BBP NINENINE Any Date", "1.0.0")]
    public class NineNinePlugin : BaseUnityPlugin
    {
        internal static ConfigEntry<bool> CfgEnabled;
        internal static ConfigEntry<string> CfgDate;
        private static ConfigEntry<bool> cfgDebug;
        private static DateTime spoof = new DateTime(2024, 9, 9);
        private static ManualLogSource log;

        private void Awake()
        {
            log = Logger;
            CfgEnabled = Config.Bind("General", "Enabled", true,
                "When true, the game's NINENINE date check sees the spoofed date below, so the secret works on any real date.");
            CfgDate = Config.Bind("General", "SpoofDate", "2024-09-09",
                "Date (yyyy-MM-dd) the game's date check sees. Keep 2024-09-09 for Baldi's Basics Plus 0.7.");
            cfgDebug = Config.Bind("Debug", "Verbose", false, "Log every patched method.");

            DateTime d;
            if (DateTime.TryParseExact(CfgDate.Value, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out d))
                spoof = d;
            else
                Logger.LogWarning("SpoofDate '" + CfgDate.Value + "' is not yyyy-MM-dd; using 2024-09-09.");

            try { ApplyPatches(); }
            catch (Exception e) { Logger.LogError("Patching failed: " + e); }
        }

        // Called by the patched game code instead of DateTime.Now / Today / UtcNow.
        public static DateTime FakeNow()
        {
            DateTime real = DateTime.Now;
            if (CfgEnabled == null || !CfgEnabled.Value) return real;
            return new DateTime(spoof.Year, spoof.Month, spoof.Day, real.Hour, real.Minute, real.Second);
        }

        private static bool IsDateGetter(MethodBase mb)
        {
            if (mb == null || mb.DeclaringType != typeof(DateTime)) return false;
            return mb.Name == "get_Now" || mb.Name == "get_Today" || mb.Name == "get_UtcNow";
        }

        private static bool Contains(byte[] hay, byte[] needle)
        {
            for (int i = 0; i + needle.Length <= hay.Length; i++)
            {
                bool ok = true;
                for (int j = 0; j < needle.Length; j++)
                    if (hay[i + j] != needle[j]) { ok = false; break; }
                if (ok) return true;
            }
            return false;
        }

        private static bool CallsDateGetter(MethodBase m, byte[] il)
        {
            for (int i = 0; i + 5 <= il.Length; i++)
            {
                if (il[i] != 0x28 && il[i] != 0x6F) continue;
                try
                {
                    int tok = BitConverter.ToInt32(il, i + 1);
                    MethodBase mb = m.Module.ResolveMethod(tok);
                    if (IsDateGetter(mb)) return true;
                }
                catch (Exception) { }
            }
            return false;
        }

        private void ApplyPatches()
        {
            Assembly asm = null;
            foreach (Assembly a in AppDomain.CurrentDomain.GetAssemblies())
                if (a.GetName().Name == "Assembly-CSharp") { asm = a; break; }
            if (asm == null) { Logger.LogError("Assembly-CSharp not found - nothing patched."); return; }

            Type[] types;
            try { types = asm.GetTypes(); }
            catch (ReflectionTypeLoadException e) { types = e.Types; }

            Harmony harmony = new Harmony("local.bbp.nineninedate");
            HarmonyMethod transpiler = new HarmonyMethod(typeof(NineNinePlugin).GetMethod("Transpiler", BindingFlags.Static | BindingFlags.NonPublic));
            // IL for "ldc.i4 2024": 20 E8 07 00 00
            byte[] year2024 = new byte[] { 0x20, 0xE8, 0x07, 0x00, 0x00 };
            BindingFlags flags = BindingFlags.Instance | BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.DeclaredOnly;

            int patched = 0;
            for (int ti = 0; ti < types.Length; ti++)
            {
                Type t = types[ti];
                if (t == null || t.ContainsGenericParameters) continue;
                List<MethodBase> methods = new List<MethodBase>();
                try
                {
                    methods.AddRange(t.GetMethods(flags));
                    methods.AddRange(t.GetConstructors(flags));
                }
                catch (Exception) { continue; }

                for (int mi = 0; mi < methods.Count; mi++)
                {
                    MethodBase m = methods[mi];
                    try
                    {
                        if (m.IsAbstract || m.ContainsGenericParameters) continue;
                        MethodBody body = m.GetMethodBody();
                        if (body == null) continue;
                        byte[] il = body.GetILAsByteArray();
                        if (il == null || !Contains(il, year2024)) continue;
                        if (!CallsDateGetter(m, il)) continue;
                        harmony.Patch(m, null, null, transpiler);
                        patched++;
                        Logger.LogInfo("Date check patched in " + t.FullName + "." + m.Name);
                    }
                    catch (Exception e)
                    {
                        if (cfgDebug.Value) Logger.LogWarning("Skipped " + t.FullName + "." + m.Name + ": " + e.Message);
                    }
                }
            }

            if (patched == 0)
                Logger.LogWarning("No date check found. This only works on Baldi's Basics Plus 0.7 (the NINENINE secret was removed in later versions).");
            else
                Logger.LogInfo("Patched " + patched + " method(s). NINENINE date check now sees " + spoof.ToString("yyyy-MM-dd") + ".");
        }

        private static IEnumerable<CodeInstruction> Transpiler(IEnumerable<CodeInstruction> instructions)
        {
            MethodInfo fake = typeof(NineNinePlugin).GetMethod("FakeNow", BindingFlags.Static | BindingFlags.Public);
            foreach (CodeInstruction ci in instructions)
            {
                MethodBase mb = ci.operand as MethodBase;
                if ((ci.opcode == OpCodes.Call || ci.opcode == OpCodes.Callvirt) && IsDateGetter(mb))
                {
                    ci.opcode = OpCodes.Call;
                    ci.operand = fake;
                }
                yield return ci;
            }
        }
    }
}
