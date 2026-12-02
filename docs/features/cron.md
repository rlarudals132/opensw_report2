# 자동 백업 스케줄 (메뉴 10) — cron

브랜치: `feature/cron` (**`feature/openssl` 을 먼저 merge 해야 한다.** 암호화 설정을 공유한다.)

## 왜 쓰는가
백업은 사람이 직접 실행하면 잊어버려서 의미가 없다.
cron(정해진 시각에 명령을 자동 실행하는 스케줄러)으로 암호화 백업을 자동화한다.

## 준비
```bash
sudo apt install -y cron           # 우분투에는 보통 이미 설치되어 있다
sudo systemctl enable --now cron   # WSL 은 sudo service cron start
```

## 사용법
메뉴 **10) Auto backup schedule**
1. **Enable auto backup**: 백업 암호를 정하고(최초 1회) 주기를 고른다. (매일 02:00 / 매주 일요일 02:00 / 1분마다(시연용))
2. **Disable auto backup**: crontab 에서 우리 항목만 지운다.
3. **Show status**: cron 실행 여부, 등록된 줄, 암호 파일, 최근 백업, 로그
4. **Run backup now**: cron 없이 같은 스크립트를 바로 한 번 실행
5. **Set backup password**: 자동 백업 암호 변경

시연할 때는 "1분마다"로 켜서 `backups/encrypted/` 에 파일이 생기는 것을 보여 준 뒤 **반드시 Disable** 한다.

## 동작 방식
```
cron → scripts/auto_backup.sh → mysqldump | openssl enc → backups/encrypted/auto_날짜.sql.enc
```
- DB를 덤프하면서 곧바로 암호화하므로 평문 `.sql` 이 디스크에 남지 않는다.
- cron 은 암호를 물어볼 수 없어서 `~/.grade_backup_key`(권한 600, 저장소 밖)에서 `-pass file:` 로 읽는다.
- 암호화 직후 복호화해서 `MySQL dump` 로 시작하는지 확인하고, 실패하면 결과 파일을 버린다. (`*.part` 로 쓰다가 성공하면 이름을 바꾼다.)
- 최근 7개만 남기고 오래된 자동 백업은 지운다. (`GRADE_BACKUP_KEEP` 으로 변경 가능)
- 결과는 `backups/auto_backup.log` 에 기록한다.
- crontab 에는 줄 끝에 `# grade-manager-auto-backup` 표식이 붙은 줄만 추가·삭제한다. 다른 항목은 건드리지 않는다.
- cron 은 PATH 가 짧아서 `auto_backup.sh` 안에서 PATH 를 직접 지정한다.

## 복원
메뉴 9(OpenSSL)의 **Restore backup** 에서 `auto_*.sql.enc` 를 고르고 메뉴 10에서 정한 암호를 입력한다.

## 한계 (서면에 적을 것)
- 암호가 파일로 저장되므로 그 파일을 읽을 수 있는 사람은 백업을 복호화할 수 있다. (권한 600과 저장소 밖 보관으로 줄임)
- 암호를 바꾸면 이전 백업은 이전 암호로만 복원된다.

## 파일
| 파일 | 설명 |
|---|---|
| `scripts/schedule.sh` | 등록·해제·상태·즉시 실행 메뉴 |
| `scripts/auto_backup.sh` | cron 이 실행하는 비대화형 백업 |
| `scripts/features.d/10_schedule.conf` | 메뉴 10 등록 |
