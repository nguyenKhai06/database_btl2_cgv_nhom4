from pathlib import Path
import subprocess, shutil, re, uuid, json

root = Path(__file__).resolve().parents[2]
db = 'CGV_N4CheckoutTest_' + uuid.uuid4().hex[:8]
assert re.fullmatch(r'CGV_N4CheckoutTest_[0-9a-f]{8}', db)
folder = root / 'output/qa' / db
shutil.copytree(root / 'sql', folder)
for p in folder.rglob('*.sql'):
    text = p.read_text(encoding='utf-8-sig').replace('CGV_Nhom4', db)
    p.write_text(text, encoding='utf-8')
# This fresh test database is never dropped/reset, even if a name collision occurs.
(folder/'00_create_db.sql').write_text(f"USE master;\nGO\nIF DB_ID(N'{db}') IS NOT NULL THROW 50000, N'Test DB already exists', 1;\nGO\nCREATE DATABASE {db} COLLATE Vietnamese_CI_AS;\nGO\n",encoding='utf-8')
def run(path):
    r = subprocess.run(['sqlcmd','-S','localhost','-E','-C','-b','-f','65001','-i',str(path)],cwd=folder,capture_output=True)
    log=(r.stdout+r.stderr).decode('utf-8',errors='replace')
    (folder/(Path(path).stem+'.log')).write_text(log,encoding='utf-8')
    return r.returncode, log
code, log = run(folder/'run_all.sql')
assert code == 0, log[-3000:]
record={'database':db,'sql_folder':str(folder),'commit':subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),'tests':[]}
for name in ['05_crud_suatchieu_test.sql','RB3_suatchieu_test.sql','RB12_nhanvien_test.sql','ToanPhan_test.sql','RB6_combo_test.sql','RB7b_khuyenmai_test.sql','04_tongtien_test.sql','test_cau_2_3.sql','test_fn_HangThanhVien.sql','test_fn_GoiYGheLienTiep.sql']:
    code, log=run(folder/'tests'/name)
    fails=re.findall(r'^\s*FAIL.*',log,re.M)
    item=dict(file=name,exit=code,fail_lines=fails)
    record['tests'].append(item)
    print(json.dumps(item,ensure_ascii=False),flush=True)
(root/'output/qa/checkout_db.json').write_text(json.dumps(record,ensure_ascii=False,indent=2),encoding='utf-8')
print('TEST DATABASE:',db,flush=True)
if any(item['exit'] != 0 or item['fail_lines'] for item in record['tests']):
    raise SystemExit('SQL verification failed; see output/qa/checkout_db.json and per-script logs')
