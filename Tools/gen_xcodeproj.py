"""Seyir.xcodeproj/project.pbxproj, paylaşılan şemalar ve iki uygulama hedefi üretir.

Hedefler:
  * Seyir       — App Store'a yönelik SwiftUI + CarPlay şablon uygulaması (iOS 17+)
  * SeyirVideo  — TrollStore ile yüklenecek deneysel CarPlay tam ekran web/video uygulaması (iOS 15+)

Xcode 16+ (objectVersion 77) klasör senkronizasyonu (PBXFileSystemSynchronizedRootGroup) kullanır.
Daha eski Xcode sürümleri için project.yml (XcodeGen) vardır.

Kullanım: python Tools/gen_xcodeproj.py
"""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

TARGETS = [
    {
        "name": "Seyir",
        "folder": "Seyir",
        "bundle_id": "com.omer.seyir",
        "info": "Config/Info.plist",
        "entitlements": "Config/Seyir.entitlements",
        "deployment": "17.0",
        "marketing": "1.0.0",
    },
    {
        "name": "SeyirVideo",
        "folder": "SeyirVideo",
        "bundle_id": "com.omer.seyir.video",
        "info": "Config/SeyirVideo-Info.plist",
        "entitlements": "Config/SeyirVideo.entitlements",
        "deployment": "15.0",
        "marketing": "1.0.0",
    },
]

_ids = {}


def oid(name: str) -> str:
    if name not in _ids:
        _ids[name] = f"5E{len(_ids) + 1:022X}"
    return _ids[name]


def build_settings(target, debug: bool) -> str:
    name = target["name"]
    settings = [
        "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;",
        f"CODE_SIGN_ENTITLEMENTS = {target['entitlements']};",
        "CODE_SIGN_STYLE = Automatic;",
        "CURRENT_PROJECT_VERSION = 1;",
        'DEVELOPMENT_TEAM = "";',
        "ENABLE_PREVIEWS = YES;",
        "GENERATE_INFOPLIST_FILE = NO;",
        f"INFOPLIST_FILE = {target['info']};",
        f"IPHONEOS_DEPLOYMENT_TARGET = {target['deployment']};",
        "LD_RUNPATH_SEARCH_PATHS = (",
        '\t"$(inherited)",',
        '\t"@executable_path/Frameworks",',
        ");",
        f"MARKETING_VERSION = {target['marketing']};",
        f"PRODUCT_BUNDLE_IDENTIFIER = {target['bundle_id']};",
        'PRODUCT_NAME = "$(TARGET_NAME)";',
        "SWIFT_EMIT_LOC_STRINGS = YES;",
        "SWIFT_STRICT_CONCURRENCY = minimal;",
        "SWIFT_VERSION = 5.0;",
        "TARGETED_DEVICE_FAMILY = 1;",
    ]
    return "\n".join("\t\t\t\t" + line for line in settings)


def scheme_xml(target) -> str:
    name = target["name"]
    target_id = oid(f"target_{name}")
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES"
      buildArchitectures = "Automatic">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{target_id}"
               BuildableName = "{name}.app"
               BlueprintName = "{name}"
               ReferencedContainer = "container:Seyir.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "{name}.app"
            BlueprintName = "{name}"
            ReferencedContainer = "container:Seyir.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "{name}.app"
            BlueprintName = "{name}"
            ReferencedContainer = "container:Seyir.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def main():
    # Kimlikleri sabit sırayla üret
    oid("project")
    oid("main_group")
    oid("config_group")
    oid("products_group")
    for target in TARGETS:
        name = target["name"]
        for key in [
            "app_ref", "info_ref", "entitlements_ref", "sync_group", "frameworks_phase",
            "sources_phase", "resources_phase", "target", "target_cfg_list",
            "target_debug", "target_release",
        ]:
            oid(f"{key}_{name}")
    oid("project_cfg_list")
    oid("proj_debug")
    oid("proj_release")

    lines = []
    add = lines.append

    add("// !$*UTF8*$!")
    add("{")
    add("\tarchiveVersion = 1;")
    add("\tclasses = {")
    add("\t};")
    add("\tobjectVersion = 77;")
    add("\tobjects = {")

    # PBXFileReference
    add("")
    add("/* Begin PBXFileReference section */")
    for target in TARGETS:
        name = target["name"]
        add(
            f'\t\t{oid("app_ref_" + name)} /* {name}.app */ = {{isa = PBXFileReference; '
            f'explicitFileType = wrapper.application; includeInIndex = 0; path = {name}.app; '
            f'sourceTree = BUILT_PRODUCTS_DIR; }};'
        )
        info_name = Path(target["info"]).name
        add(
            f'\t\t{oid("info_ref_" + name)} /* {info_name} */ = {{isa = PBXFileReference; '
            f'lastKnownFileType = text.plist.xml; path = {info_name}; sourceTree = "<group>"; }};'
        )
        ent_name = Path(target["entitlements"]).name
        add(
            f'\t\t{oid("entitlements_ref_" + name)} /* {ent_name} */ = {{isa = PBXFileReference; '
            f'lastKnownFileType = text.plist.entitlements; path = {ent_name}; sourceTree = "<group>"; }};'
        )
    add("/* End PBXFileReference section */")

    # PBXFileSystemSynchronizedRootGroup
    add("")
    add("/* Begin PBXFileSystemSynchronizedRootGroup section */")
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t{oid("sync_group_" + name)} /* {target["folder"]} */ = {{')
        add("\t\t\tisa = PBXFileSystemSynchronizedRootGroup;")
        add(f'\t\t\tpath = {target["folder"]};')
        add('\t\t\tsourceTree = "<group>";')
        add("\t\t};")
    add("/* End PBXFileSystemSynchronizedRootGroup section */")

    # Build phases
    add("")
    add("/* Begin PBXFrameworksBuildPhase section */")
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t{oid("frameworks_phase_" + name)} /* Frameworks */ = {{')
        add("\t\t\tisa = PBXFrameworksBuildPhase;")
        add("\t\t\tbuildActionMask = 2147483647;")
        add("\t\t\tfiles = (")
        add("\t\t\t);")
        add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
        add("\t\t};")
    add("/* End PBXFrameworksBuildPhase section */")

    add("")
    add("/* Begin PBXResourcesBuildPhase section */")
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t{oid("resources_phase_" + name)} /* Resources */ = {{')
        add("\t\t\tisa = PBXResourcesBuildPhase;")
        add("\t\t\tbuildActionMask = 2147483647;")
        add("\t\t\tfiles = (")
        add("\t\t\t);")
        add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
        add("\t\t};")
    add("/* End PBXResourcesBuildPhase section */")

    add("")
    add("/* Begin PBXSourcesBuildPhase section */")
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t{oid("sources_phase_" + name)} /* Sources */ = {{')
        add("\t\t\tisa = PBXSourcesBuildPhase;")
        add("\t\t\tbuildActionMask = 2147483647;")
        add("\t\t\tfiles = (")
        add("\t\t\t);")
        add("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
        add("\t\t};")
    add("/* End PBXSourcesBuildPhase section */")

    # PBXGroup
    add("")
    add("/* Begin PBXGroup section */")
    add(f'\t\t{oid("main_group")} = {{')
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    add(f'\t\t\t\t{oid("config_group")} /* Config */,')
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t\t\t{oid("sync_group_" + name)} /* {target["folder"]} */,')
    add(f'\t\t\t\t{oid("products_group")} /* Products */,')
    add("\t\t\t);")
    add('\t\t\tsourceTree = "<group>";')
    add("\t\t};")

    add(f'\t\t{oid("config_group")} /* Config */ = {{')
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t\t\t{oid("info_ref_" + name)} /* {Path(target["info"]).name} */,')
        add(f'\t\t\t\t{oid("entitlements_ref_" + name)} /* {Path(target["entitlements"]).name} */,')
    add("\t\t\t);")
    add("\t\t\tpath = Config;")
    add('\t\t\tsourceTree = "<group>";')
    add("\t\t};")

    add(f'\t\t{oid("products_group")} /* Products */ = {{')
    add("\t\t\tisa = PBXGroup;")
    add("\t\t\tchildren = (")
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t\t\t{oid("app_ref_" + name)} /* {name}.app */,')
    add("\t\t\t);")
    add("\t\t\tname = Products;")
    add('\t\t\tsourceTree = "<group>";')
    add("\t\t};")
    add("/* End PBXGroup section */")

    # PBXNativeTarget
    add("")
    add("/* Begin PBXNativeTarget section */")
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t{oid("target_" + name)} /* {name} */ = {{')
        add("\t\t\tisa = PBXNativeTarget;")
        add(f'\t\t\tbuildConfigurationList = {oid("target_cfg_list_" + name)} /* Build configuration list for PBXNativeTarget "{name}" */;')
        add("\t\t\tbuildPhases = (")
        add(f'\t\t\t\t{oid("sources_phase_" + name)} /* Sources */,')
        add(f'\t\t\t\t{oid("frameworks_phase_" + name)} /* Frameworks */,')
        add(f'\t\t\t\t{oid("resources_phase_" + name)} /* Resources */,')
        add("\t\t\t);")
        add("\t\t\tbuildRules = (")
        add("\t\t\t);")
        add("\t\t\tdependencies = (")
        add("\t\t\t);")
        add("\t\t\tfileSystemSynchronizedGroups = (")
        add(f'\t\t\t\t{oid("sync_group_" + name)} /* {target["folder"]} */,')
        add("\t\t\t);")
        add(f"\t\t\tname = {name};")
        add("\t\t\tpackageProductDependencies = (")
        add("\t\t\t);")
        add(f"\t\t\tproductName = {name};")
        add(f'\t\t\tproductReference = {oid("app_ref_" + name)} /* {name}.app */;')
        add('\t\t\tproductType = "com.apple.product-type.application";')
        add("\t\t};")
    add("/* End PBXNativeTarget section */")

    # PBXProject
    add("")
    add("/* Begin PBXProject section */")
    add(f'\t\t{oid("project")} /* Project object */ = {{')
    add("\t\t\tisa = PBXProject;")
    add("\t\t\tattributes = {")
    add("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    add("\t\t\t\tLastSwiftUpdateCheck = 1600;")
    add("\t\t\t\tLastUpgradeCheck = 1600;")
    add("\t\t\t\tTargetAttributes = {")
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t\t\t\t{oid("target_" + name)} = {{')
        add("\t\t\t\t\t\tCreatedOnToolsVersion = 16.0;")
        add("\t\t\t\t\t};")
    add("\t\t\t\t};")
    add("\t\t\t};")
    add(f'\t\t\tbuildConfigurationList = {oid("project_cfg_list")} /* Build configuration list for PBXProject "Seyir" */;')
    add("\t\t\tdevelopmentRegion = tr;")
    add("\t\t\thasScannedForEncodings = 0;")
    add("\t\t\tknownRegions = (")
    add("\t\t\t\ttr,")
    add("\t\t\t\ten,")
    add("\t\t\t\tBase,")
    add("\t\t\t);")
    add(f'\t\t\tmainGroup = {oid("main_group")};')
    add("\t\t\tminimizedProjectReferenceProxies = 1;")
    add("\t\t\tpreferredProjectObjectVersion = 77;")
    add(f'\t\t\tproductRefGroup = {oid("products_group")} /* Products */;')
    add('\t\t\tprojectDirPath = "";')
    add('\t\t\tprojectRoot = "";')
    add("\t\t\ttargets = (")
    for target in TARGETS:
        name = target["name"]
        add(f'\t\t\t\t{oid("target_" + name)} /* {name} */,')
    add("\t\t\t);")
    add("\t\t};")
    add("/* End PBXProject section */")

    # XCBuildConfiguration
    add("")
    add("/* Begin XCBuildConfiguration section */")
    add(f'\t\t{oid("proj_debug")} /* Debug */ = {{')
    add("\t\t\tisa = XCBuildConfiguration;")
    add("\t\t\tbuildSettings = {")
    proj_debug = [
        "ALWAYS_SEARCH_USER_PATHS = NO;",
        "CLANG_ENABLE_MODULES = YES;",
        "CLANG_ENABLE_OBJC_ARC = YES;",
        "COPY_PHASE_STRIP = NO;",
        "DEBUG_INFORMATION_FORMAT = dwarf;",
        "ENABLE_TESTABILITY = YES;",
        "ENABLE_USER_SCRIPT_SANDBOXING = YES;",
        "GCC_C_LANGUAGE_STANDARD = gnu17;",
        "GCC_NO_COMMON_BLOCKS = YES;",
        "GCC_OPTIMIZATION_LEVEL = 0;",
        "GCC_PREPROCESSOR_DEFINITIONS = (",
        '\t"DEBUG=1",',
        '\t"$(inherited)",',
        ");",
        "IPHONEOS_DEPLOYMENT_TARGET = 17.0;",
        "MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;",
        "ONLY_ACTIVE_ARCH = YES;",
        "SDKROOT = iphoneos;",
        'SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";',
        'SWIFT_OPTIMIZATION_LEVEL = "-Onone";',
        "SWIFT_STRICT_CONCURRENCY = minimal;",
        "SWIFT_VERSION = 5.0;",
    ]
    for line in proj_debug:
        add("\t\t\t\t" + line)
    add("\t\t\t};")
    add("\t\t\tname = Debug;")
    add("\t\t};")

    add(f'\t\t{oid("proj_release")} /* Release */ = {{')
    add("\t\t\tisa = XCBuildConfiguration;")
    add("\t\t\tbuildSettings = {")
    proj_release = [
        "ALWAYS_SEARCH_USER_PATHS = NO;",
        "CLANG_ENABLE_MODULES = YES;",
        "CLANG_ENABLE_OBJC_ARC = YES;",
        "COPY_PHASE_STRIP = NO;",
        'DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";',
        "ENABLE_NS_ASSERTIONS = NO;",
        "ENABLE_USER_SCRIPT_SANDBOXING = YES;",
        "GCC_C_LANGUAGE_STANDARD = gnu17;",
        "GCC_NO_COMMON_BLOCKS = YES;",
        "IPHONEOS_DEPLOYMENT_TARGET = 17.0;",
        "MTL_ENABLE_DEBUG_INFO = NO;",
        "SDKROOT = iphoneos;",
        "SWIFT_COMPILATION_MODE = wholemodule;",
        "SWIFT_STRICT_CONCURRENCY = minimal;",
        "SWIFT_VERSION = 5.0;",
        "VALIDATE_PRODUCT = YES;",
    ]
    for line in proj_release:
        add("\t\t\t\t" + line)
    add("\t\t\t};")
    add("\t\t\tname = Release;")
    add("\t\t};")

    for target in TARGETS:
        name = target["name"]
        for variant, key in [("Debug", "target_debug"), ("Release", "target_release")]:
            add("")
            add(f'\t\t{oid(key + "_" + name)} /* {variant} */ = {{')
            add("\t\t\tisa = XCBuildConfiguration;")
            add("\t\t\tbuildSettings = {")
            add(build_settings(target, variant == "Debug"))
            add("\t\t\t};")
            add(f"\t\t\tname = {variant};")
            add("\t\t};")
    add("/* End XCBuildConfiguration section */")

    # XCConfigurationList
    add("")
    add("/* Begin XCConfigurationList section */")
    add(f'\t\t{oid("project_cfg_list")} /* Build configuration list for PBXProject "Seyir" */ = {{')
    add("\t\t\tisa = XCConfigurationList;")
    add("\t\t\tbuildConfigurations = (")
    add(f'\t\t\t\t{oid("proj_debug")} /* Debug */,')
    add(f'\t\t\t\t{oid("proj_release")} /* Release */,')
    add("\t\t\t);")
    add("\t\t\tdefaultConfigurationIsVisible = 0;")
    add("\t\t\tdefaultConfigurationName = Release;")
    add("\t\t};")
    for target in TARGETS:
        name = target["name"]
        add("")
        add(f'\t\t{oid("target_cfg_list_" + name)} /* Build configuration list for PBXNativeTarget "{name}" */ = {{')
        add("\t\t\tisa = XCConfigurationList;")
        add("\t\t\tbuildConfigurations = (")
        add(f'\t\t\t\t{oid("target_debug_" + name)} /* Debug */,')
        add(f'\t\t\t\t{oid("target_release_" + name)} /* Release */,')
        add("\t\t\t);")
        add("\t\t\tdefaultConfigurationIsVisible = 0;")
        add("\t\t\tdefaultConfigurationName = Release;")
        add("\t\t};")
    add("/* End XCConfigurationList section */")

    add("\t};")
    add(f'\trootObject = {oid("project")} /* Project object */;')
    add("}")

    project = "\n".join(lines) + "\n"

    xcodeproj = ROOT / "Seyir.xcodeproj"
    scheme_dir = xcodeproj / "xcshareddata" / "xcschemes"
    scheme_dir.mkdir(parents=True, exist_ok=True)
    (xcodeproj / "project.pbxproj").write_text(project, encoding="utf-8", newline="\n")
    for target in TARGETS:
        (scheme_dir / f'{target["name"]}.xcscheme').write_text(scheme_xml(target), encoding="utf-8", newline="\n")

    for key, value in _ids.items():
        assert len(value) == 24, (key, value, len(value))
    print("Seyir.xcodeproj/project.pbxproj ve paylaşılan şemalar oluşturuldu:")
    for target in TARGETS:
        print(f'  - {target["name"]}.xcscheme (iOS {target["deployment"]}, {target["bundle_id"]})')


if __name__ == "__main__":
    main()
