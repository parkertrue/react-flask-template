import { describe, it, expect } from 'vitest'
import { render, screen } from '@testing-library/react'
import TextAreaField from '../TextAreaField'

const textArea = () => screen.getByRole('textbox', { name: 'About you' })

describe('TextAreaField', () => {
  it('labels a multi-line field and passes its attributes through', () => {
    render(<TextAreaField id="about" label="About you" rows={6} maxLength={500} readOnly defaultValue={'One\nTwo'} />)

    // An <input> would drop the line break
    expect(textArea()).toHaveValue('One\nTwo')
    expect(textArea()).toHaveAttribute('name', 'about')
    expect(textArea()).toHaveAttribute('rows', '6')
    expect(textArea()).toHaveAttribute('maxlength', '500')
    expect(textArea()).toHaveAttribute('readonly')
    expect(textArea()).toHaveAttribute('aria-invalid', 'false')
    expect(textArea()).not.toHaveAttribute('aria-describedby')
  })

  it('takes a name apart from its id', () => {
    render(<TextAreaField id="edit-7" name="about" label="About you" />)

    expect(textArea()).toHaveAttribute('id', 'edit-7')
    expect(textArea()).toHaveAttribute('name', 'about')
  })

  it('marks the field invalid and reads the message before the hint', () => {
    render(<TextAreaField id="about" label="About you" hint="At most 500 characters." error="Too long" />)

    expect(textArea()).toHaveAttribute('aria-invalid', 'true')
    expect(textArea()).toHaveAccessibleDescription('Too long At most 500 characters.')
  })
})
