# EC2 · RDS 배포 준비

현재 상태: 미배포. AWS 계정 연결 없음. infrastructure.yaml은 검토용이며 AWS validate-template·실제 생성 검증을 수행하지 않았습니다. 템플릿 실행만으로 앱이 배포되지는 않습니다.

## 제안 리소스

전용 VPC, 서로 다른 AZ의 서브넷 2개, t3.micro EC2 1개, gp3 12GB 부팅 볼륨, db.t4g.micro MySQL RDS 20GB, 관리형 DB 비밀정보, IAM SSM 역할. EC2는 HTTP 80만 공개하고 SSH와 3000 포트는 열지 않습니다. RDS는 공개 접근을 끄고 EC2 보안 그룹만 접속합니다. RDS는 단일 AZ이므로 고가용성 구성은 아닙니다.

## 생성 전

1. AWS 계정과 사용할 리전(예: ap-northeast-2), 결제·예산 알림을 연결합니다.
2. 리전별 인스턴스/DB 지원, 서비스 한도, IAM 권한을 확인하고 CloudFormation validate-template과 change set으로 리소스를 검토합니다.
3. 월 예상 비용은 사용 시간·요금제·크레딧에 따라 확인합니다. 무료라고 가정하지 않습니다. EC2·EBS·RDS·백업·공인 IPv4·Secrets Manager가 비용 항목입니다.
4. 검토된 change set 생성 후 실행합니다. IAM 역할 생성을 위한 CAPABILITY_IAM 승인이 필요합니다.

## 호스트·앱 설치 순서

1. 생성된 EC2에 Systems Manager Session Manager로 접속합니다. SSH 키는 사용하지 않습니다.
2. Amazon Linux에서 Node.js 24, npm, nginx, httpd-tools(htpasswd), MySQL client를 설치합니다. Node 실행 경로가 서비스 파일의 /usr/bin/node와 같은지 확인합니다. bcrypt 기능이 Apache htpasswd에 의존하므로 반드시 준비합니다.
3. 전용 서비스 계정 movielog와 /opt/movielog/.runtime 디렉터리를 만듭니다. project 소스를 /opt/movielog에 배치하고 npm ci, npm run build, 9주차 테스트를 실행합니다. Swagger는 npm run setup:swagger로 설치합니다.
4. AWS에서 DB 관리자 비밀정보를 확인합니다. RDS 공식 CA bundle을 /etc/movielog/global-bundle.pem에 저장하고 TLS로 접속해 DB에 project/work/week10-schema.sql을 최초 1회 적용합니다. 재적용 시 ALTER 중복 오류가 발생하므로 변경 이력을 관리합니다.
5. 별도 앱 DB 사용자를 만들고 movielog DB에 SELECT/INSERT/UPDATE/DELETE만 부여합니다. 스키마 변경에는 관리자 계정 또는 별도 migration 계정을 사용합니다.
6. .env.production.example을 기준으로 /etc/movielog/app.env를 만듭니다. RDS endpoint, DML 사용자, 임의의 32바이트 이상 JWT_SECRET, 정확한 프론트 Origin, DB_SSL_CA를 설정합니다. socket 변수는 넣지 않습니다. root 소유 0600으로 제한합니다. 환경값을 로그·캡처에 출력하지 않습니다.
7. movielog.service를 /etc/systemd/system에 설치하고 daemon-reload, enable --now movielog를 실행합니다. 앱 소스·node_modules는 읽기 가능, .runtime은 서비스 계정 쓰기 가능해야 합니다.
8. nginx.conf를 적용합니다. 배포판의 기존 default_server와 충돌하지 않도록 기본 서버 구성을 대체하고 nginx -t 후 서비스를 켭니다.
9. EC2 내부 /health, 외부 HTTP /health와 /docs를 확인합니다. 실제 회원가입 → 로그인 → JWT 조회 → 평점/즐겨찾기 등록을 수행합니다. 프론트 Origin에서 실제 fetch로 CORS를 검증합니다.
10. Session Manager를 닫고 다시 HTTP 요청해 systemd가 세션과 독립적으로 실행되는지 확인합니다. 공개 주소는 이 검증을 통과한 뒤 README의 미배포 표시를 교체합니다. 현재 PublicIp는 인스턴스 stop/start 시 바뀔 수 있습니다.

워크북은 HTTP 확인을 요구합니다. 실제 서비스의 비밀번호·JWT 전송에는 도메인과 HTTPS를 추가해야 합니다.

## 비용 확인 · 정리 계획

AWS Billing의 Bills와 Cost Explorer에서 실제 사용 비용·크레딧을 확인하고 날짜·서비스별 금액을 기록합니다. 현재 계정에 연결하지 않아 실제 청구 내역은 미확인입니다.

제출 후 DB 데이터가 필요한지 먼저 확인하고 백업합니다. CloudFormation 삭제 시 RDS는 Snapshot 보존 정책으로 스냅샷이 남습니다. EC2·RDS·EBS·공인 IP·백업/스냅샷·Secrets Manager 등 잔여 리소스를 확인하고 불필요한 항목을 정리합니다. RDS snapshot을 남기면 보관 비용이 발생할 수 있습니다. 청구 반영 지연도 고려해 이후 내역을 재확인합니다.

공식 참고:
- https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_CreateDBInstance.html
- https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/quickref-rds.html
- https://aws.amazon.com/rds/pricing/
- https://aws.amazon.com/vpc/pricing/
