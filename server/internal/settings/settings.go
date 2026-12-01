package settings

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"regexp"
	"strings"
	"time"

	"github.com/t5plan/t5/server/internal/store"
)

type WorkflowStep struct {
	ID     string `json:"id"`
	Title  string `json:"title"`
	Action string `json:"action"`
}

type Settings struct {
	AIDailyLimit        int             `json:"ai_daily_limit"`
	DailyReportEnabled  bool            `json:"daily_report_enabled"`
	DailyReportTime     string          `json:"daily_report_time"`
	WeeklyReportEnabled bool            `json:"weekly_report_enabled"`
	WeeklyReportTime    string          `json:"weekly_report_time"`
	ExcludedLists       []string        `json:"excluded_lists"`
	ExcludedEntityIDs   []string        `json:"excluded_entity_ids"`
	DefaultAIConfigID   string          `json:"default_ai_config_id,omitempty"`
	WorkflowSteps       []WorkflowStep  `json:"workflow_steps,omitempty"`
	Gamification        *Gamification   `json:"gamification,omitempty"`
	Personalization     *Personalization `json:"personalization,omitempty"`
	Appearances         map[string]Appearance `json:"appearances,omitempty"`
}

type Appearance struct {
	ThemeMode      string            `json:"theme_mode"`
	ColorPreset    string            `json:"color_preset"`
	PageThemeModes map[string]string `json:"page_theme_modes,omitempty"`
	UpdatedAt      int64             `json:"updated_at"`
}

type Personalization struct {
	TaskOrder []string `json:"task_order,omitempty"`
	UpdatedAt int64    `json:"updated_at"`
}

type Gamification struct {
	Points    int            `json:"points"`
	Counters  map[string]int `json:"counters"`
	Unlocked  []string       `json:"unlocked"`
	UpdatedAt int64          `json:"updated_at"`
}

type Service struct{ Store *store.Store }

var timePattern = regexp.MustCompile(`^([01]\d|2[0-3]):[0-5]\d$`)

func Default() Settings {
	return Settings{
		AIDailyLimit:      20,
		DailyReportTime:   "21:00",
		WeeklyReportTime:  "21:30",
		ExcludedLists:     []string{},
		ExcludedEntityIDs: []string{},
		WorkflowSteps:     []WorkflowStep{},
	}
}

func (s *Service) Get(ctx context.Context) (Settings, error) {
	var raw []byte
	err := s.Store.DB.QueryRowContext(ctx, `SELECT settings_json FROM account_settings WHERE account_id = 1`).Scan(&raw)
	if errors.Is(err, sql.ErrNoRows) {
		return Default(), nil
	}
	if err != nil {
		return Settings{}, err
	}
	out := Default()
	if err := json.Unmarshal(raw, &out); err != nil {
		return Settings{}, err
	}
	return out, nil
}

var workflowActions = map[string]bool{
	"today": true, "inbox": true, "focus": true, "tasks": true,
	"review": true, "focus_timer": true,
}

func (s *Service) Put(ctx context.Context, in Settings) (Settings, error) {
	if in.AIDailyLimit < 0 || in.AIDailyLimit > 1000 {
		return Settings{}, errors.New("ai_daily_limit must be 0..1000")
	}
	if !timePattern.MatchString(in.DailyReportTime) || !timePattern.MatchString(in.WeeklyReportTime) {
		return Settings{}, errors.New("report time must be HH:MM")
	}
	if in.ExcludedLists == nil {
		in.ExcludedLists = []string{}
	}
	if in.ExcludedEntityIDs == nil {
		in.ExcludedEntityIDs = []string{}
	}
	// Older clients omit gamification. Preserve the existing account value
	// rather than erasing another device's points and achievements.
	if in.Gamification == nil {
		current, err := s.Get(ctx)
		if err == nil {
			in.Gamification = current.Gamification
		}
	} else {
		if in.Gamification.Points < 0 || in.Gamification.Points > 100000000 {
			return Settings{}, errors.New("gamification points must be 0..100000000")
		}
		if len(in.Gamification.Counters) > 50 {
			return Settings{}, errors.New("gamification counters must contain at most 50 keys")
		}
		if len(in.Gamification.Unlocked) > 100 {
			return Settings{}, errors.New("gamification unlocked must contain at most 100 items")
		}
		if in.Gamification.UpdatedAt < 0 {
			return Settings{}, errors.New("gamification updated_at must be non-negative")
		}
		if in.Gamification.Counters == nil {
			in.Gamification.Counters = map[string]int{}
		}
		if in.Gamification.Unlocked == nil {
			in.Gamification.Unlocked = []string{}
		}
	}
	if in.Personalization == nil {
		current, err := s.Get(ctx)
		if err == nil {
			in.Personalization = current.Personalization
		}
	} else {
		if len(in.Personalization.TaskOrder) > 10000 {
			return Settings{}, errors.New("personalization task_order must contain at most 10000 items")
		}
		if in.Personalization.UpdatedAt < 0 {
			return Settings{}, errors.New("personalization updated_at must be non-negative")
		}
		if in.Personalization.TaskOrder == nil {
			in.Personalization.TaskOrder = []string{}
		}
		for _, id := range in.Personalization.TaskOrder {
			if len(id) == 0 || len(id) > 80 {
				return Settings{}, errors.New("personalization task id must be 1..80 characters")
			}
		}
	}
	if in.Appearances == nil {
		current, err := s.Get(ctx)
		if err == nil {
			in.Appearances = current.Appearances
		}
	} else {
		if len(in.Appearances) > 5 {
			return Settings{}, errors.New("appearances must contain at most 5 platforms")
		}
		validModes := map[string]bool{"system": true, "light": true, "dark": true}
		validPresets := map[string]bool{"mist": true, "sakura": true, "amber": true}
		validPages := map[string]bool{"today": true, "tasks": true, "issues": true, "review": true, "focus": true, "settings": true}
		for platform, appearance := range in.Appearances {
			if platform != "windows" && platform != "android" {
				return Settings{}, errors.New("appearance platform must be windows or android")
			}
			if !validModes[appearance.ThemeMode] {
				return Settings{}, errors.New("appearance theme_mode is invalid")
			}
			if !validPresets[appearance.ColorPreset] {
				return Settings{}, errors.New("appearance color_preset is invalid")
			}
			if appearance.UpdatedAt < 0 {
				return Settings{}, errors.New("appearance updated_at must be non-negative")
			}
			if len(appearance.PageThemeModes) > len(validPages) {
				return Settings{}, errors.New("appearance page_theme_modes is too large")
			}
			for page, mode := range appearance.PageThemeModes {
				if !validPages[page] || !validModes[mode] {
					return Settings{}, errors.New("appearance page theme mode is invalid")
				}
			}
		}
	}
	// Older clients omit workflow_steps. Preserve the existing account values
	// rather than erasing another device's custom workflow.
	if in.WorkflowSteps == nil {
		current, err := s.Get(ctx)
		if err == nil {
			in.WorkflowSteps = current.WorkflowSteps
		}
	}
	if len(in.WorkflowSteps) > 20 {
		return Settings{}, errors.New("workflow_steps must contain at most 20 steps")
	}
	for i := range in.WorkflowSteps {
		step := &in.WorkflowSteps[i]
		step.ID = strings.TrimSpace(step.ID)
		step.Title = strings.TrimSpace(step.Title)
		if step.ID == "" || len(step.ID) > 80 {
			return Settings{}, errors.New("workflow step id is required and must be at most 80 characters")
		}
		if step.Title == "" || len([]rune(step.Title)) > 40 {
			return Settings{}, errors.New("workflow step title is required and must be at most 40 characters")
		}
		if !workflowActions[step.Action] {
			return Settings{}, errors.New("workflow step action is invalid")
		}
	}
	raw, _ := json.Marshal(in)
	_, err := s.Store.DB.ExecContext(ctx,
		`INSERT INTO account_settings(account_id, settings_json, updated_at) VALUES(1, ?, UTC_TIMESTAMP(6))
		 ON DUPLICATE KEY UPDATE settings_json = VALUES(settings_json), updated_at = VALUES(updated_at)`, raw)
	return in, err
}

func (s *Service) Preview(candidate Settings) (Settings, error) {
	cur, err := s.Get(context.Background())
	if err != nil {
		return Settings{}, err
	}
	if candidate.AIDailyLimit == 0 {
		candidate.AIDailyLimit = cur.AIDailyLimit
	}
	if candidate.DailyReportTime == "" {
		candidate.DailyReportTime = cur.DailyReportTime
	}
	if candidate.WeeklyReportTime == "" {
		candidate.WeeklyReportTime = cur.WeeklyReportTime
	}
	return candidate, nil
}

func ParseHHMM(v string) (hour, minute int, err error) {
	if !timePattern.MatchString(v) {
		return 0, 0, fmt.Errorf("invalid HH:MM value %q", v)
	}
	_, err = fmt.Sscanf(v, "%d:%d", &hour, &minute)
	return hour, minute, err
}

func DateInTimezone(t time.Time, tz string) time.Time {
	loc, err := time.LoadLocation(tz)
	if err != nil {
		loc = time.FixedZone("CST", 8*3600)
	}
	return t.In(loc)
}
