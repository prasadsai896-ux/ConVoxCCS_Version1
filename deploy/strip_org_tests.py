import pathlib
import re

root = pathlib.Path("deploy/org-classes/classes")
assign = re.compile(
    r",?\s*(ConvoxCCS_Access_token__c|Session_Cookie__c|JWT_accesstoken__c)\s*=\s*'[^']*'"
)
for path in root.glob("*Test.cls"):
    text = path.read_text(encoding="utf-8")
    updated = assign.sub("", text)
    updated = re.sub(r",\s*\)", ")", updated)
    updated = re.sub(r"\(\s*,", "(", updated)
    if updated != text:
        path.write_text(updated, encoding="utf-8")
        print(path.name)
