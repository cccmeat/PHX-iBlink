"""Deterministic Xcode project, using Python standard library only."""
from pathlib import Path
import json, plistlib, hashlib, os
os.chdir(Path(__file__).resolve().parent.parent)
proj=Path("PHXPause.xcodeproj")
proj.mkdir(exist_ok=True)
def plist(name,values): Path(name).write_bytes(plistlib.dumps(values))
extensions={'Monitor':'com.apple.deviceactivity.monitor-extension',
            'Shield':'com.apple.ManagedSettingsUI.shield-configuration-service',
            'Actions':'com.apple.ManagedSettings.shield-action-service'}
targets=['Pause',*extensions]
objects={}
def uid(s): return hashlib.sha256(s.encode()).hexdigest()[:24].upper()
def obj(key,isa,**attrs):
    ident=uid(key)
    assert ident not in objects
    objects[ident]=dict(isa=isa,**attrs)
    return ident
def file(name,typ):
    if uid(name) in objects: return uid(name)
    return obj(name,'PBXFileReference',lastKnownFileType=typ,path=name,sourceTree='<group>')
def config(name,common):
    ids=[]
    for c in ['Debug','Release']:
        values=common.copy()
        if c=='Debug': values.update(SWIFT_OPTIMIZATION_LEVEL='-Onone',GCC_OPTIMIZATION_LEVEL='0')
        ids.append(obj(name+c,'XCBuildConfiguration',name=c,buildSettings=values,baseConfigurationReference=sign))
    return obj(name+'configs','XCConfigurationList',buildConfigurations=ids,defaultConfigurationIsVisible=0,defaultConfigurationName='Release')
def phase(target,kind,files,**kwargs):
    return obj(target+kind,'PBX'+kind+'BuildPhase',files=files,buildActionMask=2147483647,runOnlyForDeploymentPostprocessing=0,**kwargs)
def build(name,ref,**kw):return obj(name+ref,'PBXBuildFile',fileRef=ref,**kw)
sign=file('Config/Signing.xcconfig','text.xcconfig')
plist('Config/Pause.entitlements',{'com.apple.developer.family-controls':True,
                                 'com.apple.security.application-groups':['$(GROUP_ID)']})
products={}
for t in targets:
    ext=t!='Pause'
    products[t]=obj(t+'product','PBXFileReference',explicitFileType='wrapper.app-extension' if ext else 'wrapper.application',
                   path=t+('.appex' if ext else '.app'),sourceTree='BUILT_PRODUCTS_DIR',includeInIndex=0)
for t in targets:
    ext=t!='Pause'
    info=dict(CFBundleDevelopmentRegion='zh_TW',CFBundleDisplayName=t if ext else '企鵝休息站',
              CFBundleExecutable='$(EXECUTABLE_NAME)', CFBundleIdentifier='$(PRODUCT_BUNDLE_IDENTIFIER)',
              CFBundleInfoDictionaryVersion='6.0',CFBundleName='$(PRODUCT_NAME)',
              CFBundlePackageType='XPC!' if ext else 'APPL',CFBundleShortVersionString='0.1',CFBundleVersion='1',
              PauseGroup='$(GROUP_ID)', PauseRefresh='$(APP_ID).check')
    if ext: info['NSExtension']=dict(NSExtensionPointIdentifier=extensions[t],NSExtensionPrincipalClass='$(PRODUCT_MODULE_NAME).'+t)
    else:
        info.update(UILaunchScreen={},UIApplicationSceneManifest=dict(UIApplicationSupportsMultipleScenes=False),
                    UISupportedInterfaceOrientations=['UIInterfaceOrientation'+x for x in ['Portrait','PortraitUpsideDown','LandscapeLeft','LandscapeRight']],
                    BGTaskSchedulerPermittedIdentifiers=['$(APP_ID).check'],UIBackgroundModes=['fetch'])
    name='Config/'+t+'.plist'
    plist(name,info)
    file(name,'text.plist.xml')
    settings=dict(PRODUCT_NAME='$(TARGET_NAME)',PRODUCT_BUNDLE_IDENTIFIER='$(APP_ID)'+('.'+t if ext else ''),
                  SWIFT_OBJC_BRIDGING_HEADER='Shared/Rules.h',CODE_SIGN_ENTITLEMENTS='Config/Pause.entitlements',
                  INFOPLIST_FILE=name,CODE_SIGN_STYLE='Automatic',GENERATE_INFOPLIST_FILE='NO',
                  LD_RUNPATH_SEARCH_PATHS='$(inherited) @executable_path/Frameworks'+(' @executable_path/../../Frameworks' if ext else ''))
    if ext: settings.update(SKIP_INSTALL='YES',APPLICATION_EXTENSION_API_ONLY='YES')
    else: settings.update(ASSETCATALOG_COMPILER_APPICON_NAME='AppIcon',ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS='NO')
    if t=='Actions':
        for sdk in ['iphoneos','iphonesimulator']:
            for v in ['26.5','26.6','26.7','27','28']:
                settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS[sdk='+sdk+v+'*]']='$(inherited) HAS_OPEN_PARENTAL_APP'
    sources=sorted(str(x) for x in Path(t).glob('*.swift'))+['Shared/Rules.c','Shared/Storage.swift']
    if t!='Shield':sources.append('Shared/Engine.swift')
    phases=[phase(t,'Sources',[build(t,file(p,'sourcecode.swift' if p.endswith('swift') else 'sourcecode.c.c')) for p in sources]),
            phase(t,'Frameworks',[]),phase(t,'Resources',[] if ext else [build(t,file('Pause/Assets.xcassets','folder.assetcatalog'))])]
    deps=[]
    if not ext:
        embedded=[]
        for child in extensions:
            embedded.append(build('embed',products[child],settings={'ATTRIBUTES':['RemoveHeadersOnCopy']}))
            proxy=obj(child+'proxy','PBXContainerItemProxy',containerPortal=uid('root'),proxyType=1,remoteGlobalIDString=uid(child),remoteInfo=child)
            deps.append(obj(child+'dep','PBXTargetDependency',target=uid(child),targetProxy=proxy))
        phases.append(phase(t,'CopyFiles',embedded,dstPath='',dstSubfolderSpec=13,name='Embed App Extensions'))
    obj(t,'PBXNativeTarget',buildConfigurationList=config(t,settings),buildPhases=phases,buildRules=[],dependencies=deps,
        name=t,productName=t,productReference=products[t],productType='com.apple.product-type.'+('app-extension' if ext else 'application'))
file('Shared/Rules.h','sourcecode.c.h')
file('Config/Pause.entitlements','text.plist.entitlements')
prod=obj('products','PBXGroup',name='Products',sourceTree='<group>',children=list(products.values()))
allfiles=[k for k,v in objects.items() if v['isa']=='PBXFileReference' and k not in products.values()]
main=obj('main','PBXGroup',children=allfiles+[prod],sourceTree='<group>')
common=dict(SDKROOT='iphoneos',SUPPORTED_PLATFORMS='iphoneos iphonesimulator',TARGETED_DEVICE_FAMILY='2',
            SUPPORTS_MACCATALYST='NO',SWIFT_VERSION='5.0',IPHONEOS_DEPLOYMENT_TARGET='26.0',
            CLANG_ENABLE_MODULES='YES',CLANG_ENABLE_OBJC_ARC='YES',GCC_C_LANGUAGE_STANDARD='c11',SWIFT_STRICT_CONCURRENCY='minimal')
root=obj('root','PBXProject',attributes=dict(BuildIndependentTargetsInParallel='YES',LastUpgradeCheck='2600'),
        buildConfigurationList=config('global',common),compatibilityVersion='Xcode 14.0',developmentRegion='zh_TW',
        hasScannedForEncodings=0,knownRegions=['zh_TW','Base','en'],mainGroup=main,productRefGroup=prod,
        projectDirPath='',projectRoot='',targets=list(map(uid,targets)))
def encode(value,indent=0):
    if isinstance(value,dict):
        pad='\t'*indent
        return '{\n'+''.join(pad+'\t'+(key if key.replace('_','').isalnum() else json.dumps(key))+' = '+encode(v,indent+1)+';\n' for key,v in value.items())+pad+'}'
    if isinstance(value,list): return '('+''.join(encode(x)+', ' for x in value)+')'
    if isinstance(value,int): return str(value)
    return value if value.isalnum() else json.dumps(value)
(proj/'project.pbxproj').write_text('// !$*UTF8*$!\n'+encode(dict(archiveVersion=1,classes={},objectVersion=56,objects=objects,rootObject=root))+'\n')
scheme=proj/'xcshareddata'/'xcschemes'
scheme.mkdir(exist_ok=True,parents=True)
ref=f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid("Pause")}" BuildableName="Pause.app" BlueprintName="Pause" ReferencedContainer="container:PHXPause.xcodeproj"/>'
(scheme/'Pause.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.7">
 <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
  <BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref}</BuildActionEntry></BuildActionEntries>
 </BuildAction>
 <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB"><Testables/></TestAction>
 <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES">
  <BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable>
 </LaunchAction>
 <ProfileAction buildConfiguration="Release"><BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable></ProfileAction>
 <AnalyzeAction buildConfiguration="Debug"/>
 <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
