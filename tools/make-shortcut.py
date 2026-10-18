"""뒷면 탭용 단축어 파일을 만든다: 스크린샷 찍기 → 스크린샷으로 구독 등록(Trial Alarm).

사용법 (프로젝트 루트에서, iCloud에 로그인된 Mac):
    python3 tools/make-shortcut.py /tmp/unsigned.shortcut
    shortcuts sign --mode anyone --input /tmp/unsigned.shortcut --output "App/Shortcuts/며칠남았지?.shortcut"
    # 단축어 이름은 파일 이름으로 정해지므로 언어별 앱 이름으로 복사한다
    cp "App/Shortcuts/며칠남았지?.shortcut" "App/Shortcuts/Days Left?.shortcut"
    cp "App/Shortcuts/며칠남았지?.shortcut" "App/Shortcuts/あと何日？.shortcut"

앱 동작의 형식은 Apple이 공개하지 않아 커뮤니티 분석을 따랐다. 인텐트 이름·번들 ID·팀 ID가 바뀌면 다시 만든다.
"""
import plistlib
import sys
import uuid

BUNDLE_ID = "com.nimuseel.trialalarm"
TEAM_ID = "Q57XL3X3S5"
INTENT_ID = "RegisterScreenshotIntent"

screenshot_uuid = str(uuid.uuid4()).upper()

workflow = {
    "WFWorkflowClientVersion": "2700.0.0",
    "WFWorkflowMinimumClientVersion": 900,
    "WFWorkflowMinimumClientVersionString": "900",
    "WFWorkflowIcon": {"WFWorkflowIconStartColor": 4282601983, "WFWorkflowIconGlyphNumber": 59511},
    "WFWorkflowImportQuestions": [],
    "WFWorkflowInputContentItemClasses": [],
    "WFWorkflowTypes": [],
    "WFWorkflowHasShortcutInputVariables": False,
    "WFWorkflowActions": [
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.takescreenshot",
            "WFWorkflowActionParameters": {"UUID": screenshot_uuid},
        },
        {
            "WFWorkflowActionIdentifier": f"{BUNDLE_ID}.{INTENT_ID}",
            "WFWorkflowActionParameters": {
                "UUID": str(uuid.uuid4()).upper(),
                "ShowWhenRun": False,
                "AppIntentDescriptor": {
                    "AppIntentIdentifier": INTENT_ID,
                    "BundleIdentifier": BUNDLE_ID,
                    "Name": "Trial Alarm",
                    "TeamIdentifier": TEAM_ID,
                },
                # 앞 동작(스크린샷 찍기)의 결과를 인텐트의 screenshot 매개변수로 넘긴다
                "screenshot": {
                    "Value": {"OutputName": "Screenshot", "OutputUUID": screenshot_uuid, "Type": "ActionOutput"},
                    "WFSerializationType": "WFTextTokenAttachment",
                },
            },
        },
    ],
}

with open(sys.argv[1], "wb") as f:
    plistlib.dump(workflow, f, fmt=plistlib.FMT_BINARY)
