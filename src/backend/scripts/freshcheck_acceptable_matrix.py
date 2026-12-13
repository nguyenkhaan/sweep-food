"""Check the full discrete tier-2 matrix against the in-memory ASGI smoke API."""

import csv
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from itertools import product
from math import isclose, prod
from pathlib import Path
from uuid import UUID

import httpx

from src.model.enum_model import StorageMode
from src.service.freshcheck_sync_service import FreshCheckArtifact


_TIER = 'tier_2_acceptable'
_PREVIEW = '/api/freshness/previews'


def _scenarios(archetype):
    rubric = archetype['inspection_rubric']
    observed = [
        [option for option in axis['options'] if option['value'] != 'not_observed'
         and not option.get('hard_stop') and option['value'] not in axis.get('stop_if', [])]
        for axis in rubric
    ]
    ranges = archetype['sensory_tiers']
    fresh_min, fresh_max = ranges['tier_1_fresh']['score_range']
    low, high = ranges[_TIER]['score_range']
    for choices in product(*observed):
        score = 10 * prod(1 - Decimal(str(opt.get('penalty', 0))) for opt in choices)
        if low <= score <= high and not fresh_min <= score <= fresh_max:
            yield {axis['axis']: opt['value'] for axis, opt in zip(rubric, choices, strict=True)}, float(score)


def _violations(result, food_id, score, baseline, start, end):
    errors = []
    if result['freshcheck_ingredient_id'] != food_id or result['blocked'] or result['tier'] != _TIER:
        errors.append('incorrect food/tier or blocked')
    if not isclose(result.get('score') or 0, score, abs_tol=1e-6):
        errors.append('incorrect score')
    base_max = baseline['remaining_hours_max']
    expected_max = min(48, base_max * score / 10)
    expected_min = expected_max * baseline['remaining_hours_min'] / base_max if base_max else 0
    lo, hi = result['remaining_hours_min'], result['remaining_hours_max']
    if lo is None or hi is None or not (0 <= lo <= hi <= 48):
        return errors + ['invalid time window']
    if abs(lo - expected_min) > 0.11 or abs(hi - expected_max) > 0.11:
        errors.append('window inconsistent with best-tier control and 48 h cap')
    if result['expires_at'] is None or not start <= datetime.fromisoformat(result['expires_at']) - timedelta(hours=lo) <= end:
        errors.append('missing expiry or expiry differs from applied lower bound')
    return errors


async def write_matrix(
    client: httpx.AsyncClient, artifact: FreshCheckArtifact, masters: dict[str, UUID], path: Path
) -> bool:
    total = failures = unreachable = diagnostic_cases = 0
    with path.open('w', encoding='utf-8-sig', newline='') as f:
        report = csv.writer(f)
        report.writerow(['kb', 'food_id', 'food_vi', 'storage', 'answers', 'expected_score', 'actual_score', 'tier', 'hours_to_expiry', 'upper_hours', 'expires_at', 'result'])
        for food_id, food in sorted(artifact.ingredients.items()):
            archetype = artifact.archetypes[food['archetype']]
            cases = list(_scenarios(archetype))
            identity = [artifact.kb_version, food_id, food['names_vi'][0]]
            food_uuid = str(masters[food['code']])
            rubric = archetype['inspection_rubric']
            if not cases:
                # Audit every preset via the API, including incomplete and hard-stop precedence.
                unreachable += 1
                for choices in product(*(a['options'] for a in rubric)):
                    axes = list(zip(rubric, choices, strict=True))
                    answers = {a['axis']: o['value'] for a, o in axes}
                    response = await client.post(_PREVIEW, json={
                        'master_ingredient_id': food_uuid, 'storage_mode': 'REFRIGERATED', 'answers': answers,
                    })
                    result = response.json() if response.is_success else {}
                    if any(o.get('hard_stop') or o['value'] in a.get('stop_if', []) for a, o in axes):
                        ok = result.get('blocked') is True and result.get('tier') == 'tier_4_spoiled'
                    elif 'not_observed' in answers.values():
                        ok = result.get('reason_code') == 'incomplete_observation' and result.get('expires_at') is None
                    else:
                        ok = result.get('tier') is not None and result['tier'] != _TIER
                    ok = ok and result.get('freshcheck_ingredient_id') == food_id
                    report.writerow([*identity, 'REFRIGERATED', '; '.join(f'{k}={v}' for k, v in answers.items()),
                                     '', result.get('score'), result.get('tier') or result.get('reason_code'),
                                     result.get('remaining_hours_min'), result.get('remaining_hours_max'),
                                     result.get('expires_at'), 'NO_ACCEPTABLE_COMBINATION' if ok else 'unexpected diagnostic outcome'])
                    failures += not ok
                    diagnostic_cases += 1
                continue
            fresh = {
                a['axis']: next(o['value'] for o in a['options'] if o['value'] != 'not_observed'
                                and o['penalty'] == 0 and not o.get('hard_stop') and o['value'] not in a.get('stop_if', []))
                for a in rubric
            }
            for mode in StorageMode:
                body = {'master_ingredient_id': food_uuid, 'storage_mode': mode.value}
                control = await client.post(_PREVIEW, json={**body, 'answers': fresh})
                control.raise_for_status()
                baseline = control.json()
                assert baseline['tier'] == 'tier_1_fresh' and baseline['score'] == 10, (food_id, mode, baseline)
                for answers, score in cases:
                    start = datetime.now(UTC)
                    response = await client.post(_PREVIEW, json={**body, 'answers': answers})
                    end = datetime.now(UTC)
                    result = response.json() if response.is_success else {}
                    errors = (_violations(result, food_id, score, baseline, start, end)
                              if response.is_success else [f'HTTP {response.status_code}'])
                    report.writerow([*identity, mode.value, '; '.join(f'{k}={v}' for k, v in answers.items()), score,
                                     result.get('score'), result.get('tier'), result.get('remaining_hours_min'),
                                     result.get('remaining_hours_max'), result.get('expires_at'), '; '.join(errors) or 'PASS'])
                    total += 1
                    failures += bool(errors)
    print(f'Acceptable: {total} scenarios. {unreachable} foods with no preset combination in tier 2 '
          f'({diagnostic_cases} diagnostic previews). {failures} unexpected outcomes. Report: {path}')
    return failures == 0
