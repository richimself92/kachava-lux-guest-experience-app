import { IsBoolean, IsEmail, IsIn, IsOptional, IsString, MaxLength, ValidateIf } from 'class-validator';
import { EMAIL_MAX, SHORT_TEXT_MAX } from '../../common/validation/field-limits';
import { WELCOME_MARK_COMMANDS, WelcomeMarkCommand } from '../../domain/email/welcome-approval';
import { GUEST_TITLES, GuestTitle, WELCOME_LANGUAGES, WelcomeLanguage } from '../../domain/email/welcome-email';

export class WelcomeGreetingDto {
  /** `null` or absent: the guest's full name is used. */
  @IsOptional() @ValidateIf((_, value) => value !== null) @IsIn(GUEST_TITLES)
  title?: GuestTitle | null;

  /** Name after the title (or instead of the full name), when the guest's last word is not it. */
  @IsOptional() @IsString() @MaxLength(SHORT_TEXT_MAX)
  addressName?: string;
}

export class PreviewWelcomeEmailDto extends WelcomeGreetingDto {
  /** Absent: the language staff set on the stay, else the one its country suggests, else English. */
  @IsOptional() @IsIn(WELCOME_LANGUAGES)
  language?: WelcomeLanguage;

  /** OTA stays: 03 carries the guest link, 04 (default) does not. */
  @IsOptional() @IsIn(['03', '04'])
  otaLetter?: '03' | '04';
}

export class SendWelcomeEmailDto extends WelcomeGreetingDto {
  @IsIn(WELCOME_LANGUAGES)
  language!: WelcomeLanguage;

  /** The address shown in the preview; refused when the stay has another one by now. */
  @IsEmail() @MaxLength(EMAIL_MAX)
  to!: string;

  @IsOptional() @IsBoolean()
  resend?: boolean;
}

export class MarkWelcomeDto {
  @IsIn(WELCOME_MARK_COMMANDS)
  mark!: WelcomeMarkCommand;
}
