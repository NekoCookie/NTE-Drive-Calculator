# 验证角色历史证据按最近装备快照排序，缺少装备证据时不误收。
from src.storage.sqlite.user_data_dao import UserDataDao
from tests.storage.test_user_data_dao import item, snapshot


def test_observed_characters_require_equipped_and_keep_latest_order(tmp_path):
    def gear(serial, role, equipped=True):
        return dict(item(serial, 1), equipped=equipped, equipped_character_id=role)

    with UserDataDao(tmp_path / "user_data.sqlite3", account_id="test") as dao:
        dao.import_inventory_snapshot(snapshot(1, [gear(1, 10), gear(2, 20)]))
        dao.import_inventory_snapshot(snapshot(2, [
            gear(3, 10, False), gear(4, 40, False), gear(5, 30),
            gear(6, 20), gear(7, 20, False),
        ]))
        assert dao.list_observed_character_ids() == [20, 30, 10]
