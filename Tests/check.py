"""Validate source/scheme references, target wiring and plists without Xcode."""
import json, re, os, plistlib, xml.etree.ElementTree as ET
from pathlib import Path
os.chdir(Path(__file__).resolve().parent.parent)
proj=Path('PHXPause.xcodeproj')
pb=(proj/'project.pbxproj').read_text()
definitions=re.findall(r'^\s*([A-F0-9]{24}) = \{',pb,re.M)
assert len(definitions)==len(set(definitions))
assert set(definitions)==set(re.findall(r'\b[A-F0-9]{24}\b',pb))
assert pb.count('isa = PBXNativeTarget;')==4 and pb.count('isa = PBXTargetDependency;')==3
assert pb.count('SWIFT_OBJC_BRIDGING_HEADER = "Shared/Rules.h";')==8
assert pb.count('CODE_SIGN_ENTITLEMENTS = "Config/Pause.entitlements";')==8
assert pb.count('RemoveHeadersOnCopy')==3
for p in re.findall(r'\bpath = "([^"]+)";',pb):
    if not p.endswith(('.appex','.app')): assert Path(p).exists(), p
for suffix in ('swift','c','h'):
    for p in Path('.').glob('*/*.'+suffix):
        if p.parent.name!='Tests':assert str(p) in pb,p
for item in ET.parse(proj/'xcshareddata/xcschemes/Pause.xcscheme').iter('BuildableReference'):
    assert item.attrib['BlueprintIdentifier'] in definitions
for name in ('Pause','Monitor','Shield','Actions'):
    info=plistlib.loads(Path('Config/'+name+'.plist').read_bytes())
    assert info['PauseGroup']=='$(GROUP_ID)'
    if name!='Pause':
        assert info['NSExtension']['NSExtensionPrincipalClass']=='$(PRODUCT_MODULE_NAME).'+name
        assert 'final class '+name+':' in Path(name+'/'+name+'.swift').read_text()
    else:
        assert info['PauseRefresh'] in info['BGTaskSchedulerPermittedIdentifiers']
ent=plistlib.loads(Path('Config/Pause.entitlements').read_bytes())
assert ent['com.apple.developer.family-controls'] and ent['com.apple.security.application-groups']==['$(GROUP_ID)']
for f in Path('Pause/Assets.xcassets').rglob('Contents.json'):
    for image in json.loads(f.read_text()).get('images',[]):assert (f.parent/image['filename']).exists()
print('PASS: 4 targets, 3 embedded extensions, app group, entitlements, task ID, scheme and assets')
