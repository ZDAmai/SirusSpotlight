"""One-time merge of observed Sirus x3 data. Run only on an original 0.9.0 catalog."""
from pathlib import Path
import json,copy
work=Path(__file__).resolve().parent
p=work/'catalog_x3.json'
doc=json.loads(p.read_text(encoding='utf-8'))
obs=json.loads((work/'research_observations_x3.json').read_text(encoding='utf-8'))
chest='https://sirus.org/base/object/400003/x3/сундук-проклятых'
progression='https://forum.sirus.org/threads/neverest-x3-citadel-ledjanoi-korony-geroicheskii-rezhim.676341/'
record_date='2026-12-01'
existing={it['id']:it for it in doc['items']}
new={}
for it in copy.deepcopy(obs['items']):
    it['observedAt']=record_date
    it.pop('crossRealmWarning',None)
    it['status']='partial'
    for s in it['sources']:
        s['observedAt']=record_date
        s['notes']=s.pop('note','')
        if s['kind']=='vendor':
            s['location']=', '.join(z['name'] for z in s.get('zones',[]))
            for z in s['zones']:
                if z['areaID']==4812:
                    z['instance']=True
        if s['kind']=='container':
            s['chanceScope']='container'
            s['provenance']=chest
        if s['kind']=='craft':
            s['recipeIncomplete']=True
            s['reagents']=s.pop('observedReagentLinks')
            for r in s['reagents']:
                if r.get('count') is None: r.pop('count',None)
            s['notes']='Подтверждена связь с рецептом 55208 и четыре реагента. Количество титанового слитка — 3 за изготовление. Остальные количества, выход и требуемый навык пока не подтверждены.'
    new[it['id']]=it
new[49908]['notes']='В базе: 25 записей существ, 17 контейнеров (проверен один), 4 торговца; остальные связи пока не собраны.'
new[50818]['notes']='Карточка x3 указывает Сундук Проклятых. Источник из раздела коллекций x5 не перенесён. Рейд и условия доступа к сундуку на x3 не подтверждены.'
new[37663]['subtype']='Металл и камни'
new[37663]['notes']='Найден рецепт, но расчёт полного списка материалов заблокирован, пока не известны выход и все количества.'
new[49908]['subtype']='Разное (хозяйственные товары)'
for iid,name in [(41163,'Титановый слиток'),(36860,'Извечный огонь'),(35624,'Извечная земля'),(35627,'Извечная тьма')]:
    new[iid]={'id':iid,'name':name,'category':'materials','status':'indexed','provenance':new[37663]['provenance'],'observedAt':record_date,'notes':'Реагент рецепта 55208. Собственная карточка источников ещё не проверена.'}
def container_source(chance):
    return {'kind':'container','name':'Сундук Проклятых','objectID':400003,'chance':chance,'chanceScope':'container','availability':'unknown','observedAt':record_date,'provenance':chest,'notes':'Шанс указан для содержимого контейнера. Местонахождение контейнера, условия получения и доступность на x3 пока не подтверждены.'}
weapons=[
(50730,'Глоренцельг, священный клинок Серебряной Длани','Меч'),
(50731,'Аркус, большой посох Антонидаса','Посох'),
(50732,"Прилив Крови, клинок агонии Кел'Тузада",'Меч'),
(50733,"Фал'инраш, Защитник Кель'Таласа",'Арбалет'),
(50734,'Королевский скипетр Теренаса II','Дробящее'),
(50735,'Клятвохранитель, алебарда предводителя следопытов','Древковое'),
(50736,'Падение Небес, крис вечной лжи','Кинжал'),
(50737,'Зов хаоса, топор королей Лордерона','Топор'),
(50738,'Митриос, наследие Бронзоборода','Дробящее')]
new[49908]['sources'].append(container_source(17))
for iid,name,typ in weapons:
    s=container_source(11.111)
    s['availabilityProvenance']=progression
    s['notes']+=' Сам предмет помечен в таблице как героический. Открытие героической ЦЛК анонсировано на 03.12.2026 18:00 МСК; точный режим контейнера пока не проверен.'
    new[iid]={'id':iid,'name':name,'category':'weapons','subtype':typ,'ilvl':284,'status':'partial','provenance':chest,'observedAt':record_date,'sources':[s]}
for iid,name in [(52025,'Знак освящения покорителя'),(52026,'Знак освящения защитника'),(52027,'Знак освящения завоевателя')]:
    new[iid]={'id':iid,'name':name,'category':'other','subtype':'Жетоны экипировки','ilvl':264,'status':'partial','provenance':chest,'observedAt':record_date,'sources':[container_source(33.333)]}
new[50274]={'id':50274,'name':'Осколок Льда Тьмы','category':'other','status':'partial','provenance':chest,'observedAt':record_date,'sources':[container_source(75)]}
new[160000]={'id':160000,'name':'Очки доблести','category':'other','subtype':'Валюта','status':'indexed','provenance':new[49908]['provenance'],'observedAt':record_date,'notes':'Указана как валюта в карточке древнейшего саронита. Подробные способы заработка пока не собраны.'}
# 170617 already exists with a source in 0.9.0; preserve it unchanged.
for s in new[49908]['sources']:
    if s.get('currencyID')==160000:
        s['availability']='announced-not-confirmed-live'
        s['availabilityProvenance']=progression
        s['notes']='Цена из строки торговца: 2000 ОД. Продажа анонсирована на четверг после освоения ЦЛК 25 гер., не ранее 10.12.2026. Подтверждения запуска нет.'
assert not set(new)&set(existing),'Already merged or duplicate ID; refuse overwrite'
doc['date']=record_date
doc['coverage']='seed-partial-plus-2026-12-01-observations'
doc['items'].extend(new.values())
p.write_text(json.dumps(doc,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print('new cards',len(new),'new with sources',sum(bool(i.get('sources')) for i in new.values()),'new relations',sum(len(i.get('sources',[])) for i in new.values()),'all',len(doc['items']),sum(bool(i.get('sources')) for i in doc['items']))
