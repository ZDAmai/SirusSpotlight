"""Installable test tree. Never writes the release catalog or updater metadata."""
import argparse
import json
from pathlib import Path
import re
import shutil

ROOT=Path(__file__).resolve().parent.parent

def prepare(catalog, output):
    addon=output/"SirusSpotlight"
    addon.mkdir(parents=True,exist_ok=True)
    toc=(ROOT/"SirusSpotlight.toc").read_text(encoding="utf-8")
    version=re.search(r"^## Version: ([^\r\n]+)$",toc,re.M)
    if not version:
        raise ValueError("Missing version")
    version=version.group(1)
    pilot=version+"-pilot4"
    coverage=json.loads((catalog.parent/"coverage.json").read_text(encoding="utf-8"))
    # This is explicitly a manually installed test build. Do not have the
    # launcher silently replace it with main while the user is testing.
    toc=re.sub(r"^## X-Sirus-Update:.*\n","",toc,flags=re.M)
    toc=re.sub(r"^## Version: .+$","## Version: "+pilot,toc,flags=re.M)
    toc=re.sub(r"^## Title: .+$","## Title: Sirus Spotlight (TEST)",toc,flags=re.M)
    (addon/"SirusSpotlight.toc").write_text(toc,encoding="utf-8")
    for line in toc.splitlines():
        p=line.strip()
        if not p or p.startswith("#"):
            continue
        if p=="Catalog_x3.lua":
            shutil.copyfile(catalog,addon/p)
        elif p=="Core.lua":
            code=(ROOT/p).read_text(encoding="utf-8")
            old=f'SP.version = "{version}"'
            if old not in code:
                raise ValueError("Version mismatch")
            (addon/p).write_text(code.replace(old,f'SP.version = "{pilot}"',1),encoding="utf-8")
        else:
            shutil.copyfile(ROOT/p,addon/p)
    for name in ("README.txt","CHANGELOG.txt"):
        shutil.copyfile(ROOT/name,addon/name)
    shutil.copytree(ROOT/"Media",addon/"Media",dirs_exist_ok=True)
    (addon/"PILOT_README.txt").write_text(
        "ПРОБНАЯ СБОРКА SIRUS SPOTLIGHT\n"
        "Положите папку SirusSpotlight в Interface/AddOns. Если уже установлена\n"
        "обычная версия, сохраните копию старой папки за пределами AddOns.\n"
        "Не удаляйте WTF: там сохраняются настройки и цели.\n"
        f"Откройте /spotlight. Внизу должна быть версия {pilot}.\n"
        f"База неполная: {coverage['items']} предметов, {coverage['withSources']} со способами получения, {coverage['sourceRecords']} записей источников.\n"
        f"Только карточки: {coverage['indexedOnly']}; отдельно на проверке: {coverage['technicalReview']}.\n"
        "Новый компактный каталог: нажмите на строку предмета для карточки; Каталог возвращает список.\n"
        "Категории раскрываются по клику; выберите подраздел или все предметы раздела.\n"
        "Карточка получения показывает способ, шанс, цель и локации отдельными блоками.\n"
        "Кнопка «Внешний вид» вызывает примерочную для экипировки; модель спутника доступна только при известных ID.\n"
        "«Отслеживать» добавляет задачу в квестовый трекер. Трекер можно перетащить за заголовок.\n"
        "Проверьте ID 3191, 2770, 2840, 13505, 155919, 13335, 774, 157648: источники, рецепт, карту, шанс, поиск.\n"
        "Лаунчер не должен автоматически обновлять эту сборку из main: ссылка\n"
        "обновления удалена. Если он всё же обновляет установку, временно\n"
        "отключите автообновление этого аддона. Для возврата замените папку\n"
        "стабильной версией. Не держите две копии в AddOns одновременно.\n",
        encoding="utf-8")
    return addon

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--catalog",required=True,type=Path)
    p.add_argument("--output-dir",required=True,type=Path)
    a=p.parse_args()
    print(prepare(a.catalog,a.output_dir))
