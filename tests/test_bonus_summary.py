# 测试分配结果属性汇总与对比逻辑。
import unittest
from types import SimpleNamespace

from src.features.allocation.bonus_summary import (
    BonusSummaryContext,
    aligned_bonus_comparison_rows,
    bonus_rows_for_mode,
    has_bonus_delta,
    merge_bonus_row_lists,
    split_loadout_sources,
    synthesize_character_bonus_rows,
)


class BonusSummaryTests(unittest.TestCase):
    def test_context_reads_equipment_presentation_stat_and_weapon_catalogs(self):
        window = SimpleNamespace(
            roles_db={"A": {}},
            weapons_db={"测试弧盘": {"level": 80}},
            stats_config={"tape_main_stat_values": {"暴击率%": 30.0}},
            scoring_engine=None,
        )
        ctx = BonusSummaryContext.from_window(window)
        self.assertEqual({"暴击率%": 30.0}, ctx.stats_config["tape_main_stat_values"])
        self.assertIn("测试弧盘", ctx.weapons_db)

    def test_split_loadout_sources_separates_tape_and_drives(self):
        tape, drives = split_loadout_sources(
            [
                {"type": "tape", "main_stats": "攻击力%", "uid": "t1"},
                {"type": "drive", "shape_id": "H_3", "uid": "d1"},
            ]
        )
        self.assertEqual("t1", tape["uid"])
        self.assertEqual(["d1"], [drive["uid"] for drive in drives])

    def test_synthesize_character_bonus_rows_combines_panel_stats(self):
        rows = synthesize_character_bonus_rows(
            [
                ("攻击力白值", 1000),
                ("攻击力%", 50),
                ("攻击力", 120),
            ]
        )
        self.assertEqual([("总攻击力", 1620.0), ("小攻击", 120.0)], rows)

    def test_aligned_bonus_comparison_rows_reports_delta(self):
        aligned = aligned_bonus_comparison_rows(
            [("暴击率%", 30.0)],
            [("暴击率%", 36.5)],
        )
        self.assertEqual(1, len(aligned))
        self.assertEqual(6.5, aligned[0]["delta"])
        self.assertTrue(has_bonus_delta(aligned[0]))

    def test_bonus_rows_for_mode_character_includes_role_and_equipment(self):
        ctx = BonusSummaryContext(
            roles_db={"A": {
                "level": 80,
                "sub_stats": {"攻击力白值": 600},
                "level_sub_stats": {"80": {"攻击力白值": 600}},
                "weapon": {"name": "测试弧盘", "level": 80},
            }},
            shape_areas={},
            stats_config={},
            stat_alias_mapping={},
            weapons_db={"测试弧盘": {
                "level": 80,
                "level_sub_stats": {"80": {"攻击力白值": 400}},
            }},
        )
        rows = bonus_rows_for_mode(
            ctx,
            "A",
            None,
            [{"sub_stats": {"暴击率%": 5.0}, "shape_id": "H_3"}],
            mode="character",
        )
        self.assertTrue(any(stat == "暴击率%" for stat, _value in rows))
        self.assertIn(("总攻击力", 1063.0), rows)

    def test_equipment_summary_includes_gold_crit_tape_main_stat(self):
        ctx = BonusSummaryContext(
            roles_db={},
            shape_areas={},
            stats_config={"tape_main_stat_values": {"暴击率%": 30.0}},
            stat_alias_mapping={},
        )
        rows = bonus_rows_for_mode(
            ctx,
            "A",
            {
                "main_stats": "暴击率%",
                "quality": "Gold",
                "sub_stats": {"暴击率%": 10.0},
            },
            [{"shape_id": "H_3", "sub_stats": {"暴击率%": 3.0}}],
        )
        self.assertIn(("暴击率%", 43.0), rows)

    def test_merge_bonus_row_lists_sums_same_stat(self):
        ctx = BonusSummaryContext({}, {}, {}, {})
        rows = merge_bonus_row_lists(ctx, [("暴击率%", 10)], [("暴击率%", 5)])
        self.assertEqual([("暴击率%", 15.0)], rows)
