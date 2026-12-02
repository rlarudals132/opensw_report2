# 암호화 백업·복원 (메뉴 9) — OpenSSL

브랜치: `feature/openssl`

## 왜 쓰는가
학생 성적이 든 DB 백업 파일(`.sql`)은 평문이라 유출되면 그대로 읽힌다.
OpenSSL로 암호화하면 백업 파일이 새어 나가도 암호 없이는 읽을 수 없다.

## 준비
```bash
sudo apt install -y openssl        # 우분투에는 보통 이미 설치되어 있다
```

## 사용법
메뉴 **9) Backup & Restore**
1. **Create backup**: `mysqldump` 로 `backups/grade_날짜_시간.sql` 생성
2. **Encrypt backup**: 백업을 고르고 암호를 두 번 입력 → `backups/encrypted/*.sql.enc` 생성, 평문 삭제 여부 선택
3. **Restore backup**: 암호화된 백업을 고르고 암호 입력 → 복호화 후 `students` 테이블 복원 (덮어쓰기 확인)

## 동작 방식
```
openssl enc -aes-256-cbc -pbkdf2 -iter 100000 -salt -in X.sql -out X.sql.enc -pass fd:3
```
- 암호 + salt(랜덤) → PBKDF2(100,000회 반복)로 키(32B)와 IV를 만든다. 암호를 그대로 키로 쓰지 않는다.
- AES-256-CBC: 데이터를 16바이트 블록으로 나눠 앞 블록의 암호문과 XOR한 뒤 암호화한다.
- 결과 파일: `Salted__` + salt(8B) + 암호문. 암호와 키는 파일에 저장되지 않는다.
- 암호는 명령어에 쓰지 않고 `-pass fd:3`(파일 디스크립터)로 넘겨서 `ps` 로 보이지 않는다.
- 암호화 직후 바로 복호화해서 `MySQL dump` 로 시작하는지 확인한다. 복원 때 암호가 틀려도 같은 방식으로 걸러진다.
- `umask 077` 로 백업 파일은 본인만 읽을 수 있다.

## 한계
- 대칭키 방식이라 **암호를 잃어버리면 복구할 수 없다.**
- CBC 방식은 변조 여부를 확인하지 못한다. 복호화 후 형식 검사로 대신한다.

## 파일
| 파일 | 설명 |
|---|---|
| `scripts/backup.sh` | 백업·암호화·복원 메뉴 |
| `scripts/backup_env.sh` | 백업 경로·OpenSSL 옵션 (cron 브랜치도 사용) |
| `scripts/features.d/09_backup.conf` | 메뉴 9 등록 |
