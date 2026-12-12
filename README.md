# Universal On/Off

유니버설 컨트롤 전체 ON/OFF를 전환하는 macOS 메뉴 막대 앱입니다. Swift, AppKit, SwiftUI와 Objective-C 브리지로 구성합니다.

## 실행

```sh
zsh scripts/build.sh
open "dist/Universal OnOff.app"
```

- 메뉴 막대 아이콘 왼쪽 클릭: 유니버설 컨트롤 전체 ON/OFF
- 오른쪽 클릭 또는 Option 클릭: 설정 창
- ON: 유니버설 컨트롤 사용 허용. 특정 기기가 연결되었다는 의미는 아닙니다.
- OFF: 사용 중지 및 모든 기기 연결 해제
- 외부에서 바뀐 설정은 2초 간격으로 읽어 아이콘에 반영합니다.
- 로그인 시 자동 실행은 설정에서 변경할 수 있습니다.

손쉬운 사용, 화면 녹화, AppleScript 자동화 권한이 필요하지 않습니다. 이전 버전의 손쉬운 사용 허용 항목은 더 이상 사용하지 않습니다. 제어 센터 조작, 기기 이름 입력, 목록 조회 기능은 제거했습니다.

ON으로 바꾸면 기기 연결은 기존 macOS 자동 재연결/가장자리 연결 설정을 따릅니다. 자동 재연결이 꺼져 있으면 ON만으로 특정 Mac에 연결되지 않을 수 있습니다. 앱은 이 설정들을 바꾸지 않습니다. 양쪽 기기의 Apple 계정, Wi-Fi/Bluetooth 등 Apple의 기본 사용 조건은 그대로 필요합니다.

## 구현과 제한

`Sources/UVCSettingsBridge`에서 `UniversalControl.framework`를 동적으로 불러오고 `UVCPreferences.sharedPreferences`의 `enabled` / `setEnabled:`를 호출합니다. 설정 변경 후 값을 다시 읽어 확인합니다. 내부 API를 사용할 수 없으면 상태를 ‘확인 불가’로 표시하며 UI 자동화로 대체하지 않습니다.

비공개 API이므로 macOS 업데이트에 따라 동작이 달라질 수 있습니다. macOS 26.6.2 (25G83)에서 전체 ON/OFF 및 시스템 서비스 반영을 확인했습니다. 최소 실행 버전은 macOS 13이며 다른 버전의 비공개 API 호환성은 검증하지 않았습니다.

기본 빌드는 로컬 ad-hoc 서명을 사용하며 공증은 포함하지 않습니다. 빌드 스크립트는 앱이 실행 중이면 교체를 거부합니다. 손쉬운 사용 권한을 사용하지 않으므로 재빌드 후 해당 권한을 재등록할 필요도 없습니다.

## 검증

```sh
swift test
```

외부 설정 변경 직후의 전환, 중복 클릭 방지, API 실패 시 잘못된 OFF 표시 방지를 검증합니다.

별도 CLI PoC도 남겨두었습니다. OFF 명령은 실제 기기 연결을 해제합니다.

```sh
mkdir -p .build/research
clang -Wall -Wextra -fobjc-arc -framework Foundation tools/uvc-settings-poc/main.m -o .build/research/uvc-settings-poc
.build/research/uvc-settings-poc status
.build/research/uvc-settings-poc off
.build/research/uvc-settings-poc on
python3 tools/uvc-settings-poc/verify.py
```

검증 스크립트는 OFF→ON 후 원래 설정 값으로 복구합니다. 기존 연결 세션까지 복구하는 것은 아닙니다.

[Apple 유니버설 컨트롤 사용 설명서](https://support.apple.com/ko-kr/102459)
