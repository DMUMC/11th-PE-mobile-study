# 문제 해결 기록

## 1. 9주차 소스가 현재 폴더에 없음
- 증상: 현재 Week09_Vector_BE/project에 소스·package.json 없음.
- 확인: Git week09_Vector_be 브랜치에는 66개 소스 파일 존재.
- 수정: 브랜치 원본 파일을 새 Week10_Vector_BE/project로 복원. 기존 체크아웃은 변경하지 않음.
- 재검증: Nest 빌드 성공, 9주차 unit/integration 14개 통과.

## 2. 기존 DB 접속 거부
- 증상: 로컬 MySQL root 비밀번호 없는 접속이 거부됨.
- 확인: Access denied for user root, using password NO.
- 수정: 기존 DB 대신 독립된 MySQL 데이터 디렉터리·3307 포트 사용. DB 초기화 후 별도 앱 사용자에 DML 권한만 부여.
- 재검증: 실제 HTTP 가입/로그인과 평점·즐겨찾기 생성 후 MySQL 행 개수 각 1 확인. 중복 요청 409 확인.

## 3. 운영 배포 설정 보완
- 증상: 개발용 기본 Origin과 DB 설정만 존재하고 배포 후 프로세스 관리·RDS TLS 설정이 없음.
- 확인: 기존 main.ts의 localhost 기본값, database.config.ts의 synchronize:false 확인.
- 수정: 운영 환경파일 예제, 필수 운영값 검증, RDS CA 검증, migrationsRun:false, graceful shutdown, DB health, nginx와 systemd 예제 추가.
- 재검증: 새 설정을 포함한 빌드 성공. 실제 Chromium의 프론트 Origin http://127.0.0.1:8080에서 JWT 조회 응답 읽기 성공. 허용하지 않은 Origin의 CORS 허용 헤더 없음 확인. 설정 테스트는 production-config-tests.log 참고.

## 4. 공개 URL 발급 불가
- 증상: EC2/RDS HTTP 주소가 없음.
- 확인: AWS CLI·로컬 AWS 자격증명·SSH 키 없음. 사용자도 기존 리소스가 없다고 확인.
- 수정: AWS 생성은 하지 않고 전용 EC2/RDS CloudFormation 검토 템플릿과 설치·비용·정리 절차 작성.
- 재검증: 로컬 http://127.0.0.1:3010으로 실제 API 동작 확인. AWS 배포·RDS·세션 종료 후 생존·실제 비용 확인은 미검증. CloudFormation은 AWS 검증을 실행하지 않음.
