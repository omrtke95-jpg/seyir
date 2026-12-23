"""Seyir.xcodeproj/project.pbxproj ve paylaşılan şemayı üretir.

Tek hedef: Seyir (iPhone, iOS 17+, SwiftUI). CarPlay entegrasyonu/entitlement'ı yoktur.

Xcode 16+ (objectVersion 77) klasör senkronizasyonu (PBXFileSystemSynchronizedRootGroup) kullanır.
Daha eski Xcode sürümleri için project.yml (XcodeGen) vardır.

Kullanım: python Tools/gen_xcodeproj.py
"""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

TARGET = {
    "name": "Seyir",
    "folder": "Seyir",
    "bundle_id": "com.omer.seyir",
    "info": "Config/Info.plist",
    "deployment": "17.0",
    "marketing": "1.0.0",
}

_ids = {}


def oid(name: str) -> str:
    if name not in _ids:
        _ids[name] = f"5E{len(_ids) + 1:022X}"
    return _ids[name]


def scheme_xml() -> str:
    name = TARGET["name"]
    target_id = oid("target")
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
    for key in [
        "app_ref", "info_ref", "sync_group", "frameworks_phase", "sources_phase",
        "resources_phase", "main_group", "config_group", "products_group",
        "target", "target_cfg_list", "project", "project_cfg_list",
        "proj_debug", "proj_release", "target_debug", "target_release",
    ]:
        oid(key)

    name = TARGET["name"]
    info_name = Path(TARGET["info"]).name
    folder = TARGET["folder"]

    project = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 77;
	objects = {{

/* Begin PBXFileReference section */
		{oid("app_ref")} /* {name}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = {name}.app; sourceTree = BUILT_PRODUCTS_DIR; }};
		{oid("info_ref")} /* {info_name} */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = {info_name}; sourceTree = "<group>"; }};
/* End PBXFileReference section */

/* Begin PBXFileSystemSynchronizedRootGroup section */
		{oid("sync_group")} /* {folder} */ = {{
			isa = PBXFileSystemSynchronizedRootGroup;
			path = {folder};
			sourceTree = "<group>";
		}};
/* End PBXFileSystemSynchronizedRootGroup section */

/* Begin PBXFrameworksBuildPhase section */
		{oid("frameworks_phase")} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{oid("main_group")} = {{
			isa = PBXGroup;
			children = (
				{oid("config_group")} /* Config */,
				{oid("sync_group")} /* {folder} */,
				{oid("products_group")} /* Products */,
			);
			sourceTree = "<group>";
		}};
		{oid("config_group")} /* Config */ = {{
			isa = PBXGroup;
			children = (
				{oid("info_ref")} /* {info_name} */,
			);
			path = Config;
			sourceTree = "<group>";
		}};
		{oid("products_group")} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{oid("app_ref")} /* {name}.app */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{oid("target")} /* {name} */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {oid("target_cfg_list")} /* Build configuration list for PBXNativeTarget "{name}" */;
			buildPhases = (
				{oid("sources_phase")} /* Sources */,
				{oid("frameworks_phase")} /* Frameworks */,
				{oid("resources_phase")} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			fileSystemSynchronizedGroups = (
				{oid("sync_group")} /* {folder} */,
			);
			name = {name};
			packageProductDependencies = (
			);
			productName = {name};
			productReference = {oid("app_ref")} /* {name}.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{oid("project")} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1600;
				LastUpgradeCheck = 1600;
				TargetAttributes = {{
					{oid("target")} = {{
						CreatedOnToolsVersion = 16.0;
					}};
				}};
			}};
			buildConfigurationList = {oid("project_cfg_list")} /* Build configuration list for PBXProject "Seyir" */;
			developmentRegion = tr;
			hasScannedForEncodings = 0;
			knownRegions = (
				tr,
				en,
				Base,
			);
			mainGroup = {oid("main_group")};
			minimizedProjectReferenceProxies = 1;
			preferredProjectObjectVersion = 77;
			productRefGroup = {oid("products_group")} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{oid("target")} /* {name} */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{oid("resources_phase")} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{oid("sources_phase")} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
		{oid("proj_debug")} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_TESTABILITY = YES;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				GCC_NO_COMMON_BLOCKS = YES;
				GCC_OPTIMIZATION_LEVEL = 0;
				GCC_PREPROCESSOR_DEFINITIONS = (
					"DEBUG=1",
					"$(inherited)",
				);
				IPHONEOS_DEPLOYMENT_TARGET = {TARGET["deployment"]};
				MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
				ONLY_ACTIVE_ARCH = YES;
				SDKROOT = iphoneos;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
				SWIFT_STRICT_CONCURRENCY = minimal;
				SWIFT_VERSION = 5.0;
			}};
			name = Debug;
		}};
		{oid("proj_release")} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				GCC_NO_COMMON_BLOCKS = YES;
				IPHONEOS_DEPLOYMENT_TARGET = {TARGET["deployment"]};
				MTL_ENABLE_DEBUG_INFO = NO;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_STRICT_CONCURRENCY = minimal;
				SWIFT_VERSION = 5.0;
				VALIDATE_PRODUCT = YES;
			}};
			name = Release;
		}};
		{oid("target_debug")} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_TEAM = "";
				ENABLE_PREVIEWS = YES;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = {TARGET["info"]};
				IPHONEOS_DEPLOYMENT_TARGET = {TARGET["deployment"]};
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = {TARGET["marketing"]};
				PRODUCT_BUNDLE_IDENTIFIER = {TARGET["bundle_id"]};
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_STRICT_CONCURRENCY = minimal;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = 1;
			}};
			name = Debug;
		}};
		{oid("target_release")} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_TEAM = "";
				ENABLE_PREVIEWS = YES;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = {TARGET["info"]};
				IPHONEOS_DEPLOYMENT_TARGET = {TARGET["deployment"]};
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = {TARGET["marketing"]};
				PRODUCT_BUNDLE_IDENTIFIER = {TARGET["bundle_id"]};
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_STRICT_CONCURRENCY = minimal;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = 1;
			}};
			name = Release;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{oid("project_cfg_list")} /* Build configuration list for PBXProject "Seyir" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{oid("proj_debug")} /* Debug */,
				{oid("proj_release")} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{oid("target_cfg_list")} /* Build configuration list for PBXNativeTarget "{name}" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{oid("target_debug")} /* Debug */,
				{oid("target_release")} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {oid("project")} /* Project object */;
}}
"""

    xcodeproj = ROOT / "Seyir.xcodeproj"
    scheme_dir = xcodeproj / "xcshareddata" / "xcschemes"
    scheme_dir.mkdir(parents=True, exist_ok=True)
    (xcodeproj / "project.pbxproj").write_text(project, encoding="utf-8", newline="\n")
    (scheme_dir / f'{TARGET["name"]}.xcscheme').write_text(scheme_xml(), encoding="utf-8", newline="\n")

    for key, value in _ids.items():
        assert len(value) == 24, (key, value, len(value))
    print("Seyir.xcodeproj/project.pbxproj ve Seyir.xcscheme oluşturuldu (tek hedef, CarPlay yok).")


if __name__ == "__main__":
    main()
