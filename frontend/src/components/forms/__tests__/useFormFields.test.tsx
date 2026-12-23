import { describe, it, expect } from 'vitest'
import type { ChangeEvent } from 'react'
import { render, renderHook, screen, act } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import TextAreaField from '../TextAreaField'
import SelectField from '../SelectField'
import { useFormFields } from '../useFormFields'

// A form holding one field, as FormField renders it
function formWith(name: string, type = 'text') {
  const form = document.createElement('form')
  const input = document.createElement('input')
  input.name = name
  input.type = type
  form.append(input)
  return { form, input }
}

type FieldElement = HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement

// The change event React hands a field's onChange
const changeOf = (field: FieldElement) => ({ target: field }) as ChangeEvent<FieldElement>

describe('useFormFields', () => {
  it.each([
    ['the starting values', undefined, { content: 'Start' }],
    ['the values given', { content: 'Next' }, { content: 'Next' }],
  ])('reset goes back to %s, with no messages', (_, nextValues, expected) => {
    const { result } = renderHook(() => useFormFields({ content: 'Start' }))
    const { form, input } = formWith('content')
    input.value = 'Typed'
    act(() => result.current.handleChange(changeOf(input)))
    act(() => { result.current.validate(form, { content: 'Too short' }) })
    expect(result.current.errors).toEqual({ content: 'Too short' })

    act(() => result.current.reset(nextValues))

    expect(result.current.values).toEqual(expected)
    expect(result.current.errors).toEqual({})
  })

  it('takes whether a checkbox is ticked as its value, and clears its message', () => {
    const { result } = renderHook(() => useFormFields({ accept: false }))
    const { form, input } = formWith('accept', 'checkbox')
    act(() => { result.current.validate(form, { accept: 'Required' }) })

    input.checked = true
    act(() => result.current.handleChange(changeOf(input)))

    expect(result.current.values).toEqual({ accept: true })
    expect(result.current.errors).toEqual({ accept: undefined })
  })

  it('holds what a TextAreaField and a SelectField hold, and focuses either when invalid', async () => {
    const user = userEvent.setup()
    function Form() {
      const { values, errors, handleChange, validate } = useFormFields({ about: '', country: '' })
      return (
        <form
          noValidate
          onSubmit={e => {
            e.preventDefault()
            validate(e.currentTarget, {
              about: values.about ? undefined : 'Say something',
              country: values.country ? undefined : 'Choose one',
            })
          }}
        >
          <TextAreaField id="about" label="About you" value={values.about} onChange={handleChange} error={errors.about} />
          <SelectField id="country" label="Country" value={values.country} onChange={handleChange} error={errors.country}>
            <option value="">Choose...</option>
            <option value="ca">Canada</option>
          </SelectField>
          <button type="submit">Save</button>
        </form>
      )
    }
    render(<Form />)
    const about = screen.getByLabelText('About you')
    const country = screen.getByLabelText('Country')
    const save = screen.getByRole('button', { name: 'Save' })

    await user.click(save)
    expect(about).toHaveFocus()
    expect(about).toHaveAccessibleDescription('Say something')

    await user.type(about, 'One{Enter}Two')
    expect(about).toHaveValue('One\nTwo')
    expect(about).not.toHaveAccessibleDescription()

    await user.click(save)
    expect(country).toHaveFocus()
    expect(country).toHaveAccessibleDescription('Choose one')

    await user.selectOptions(country, 'Canada')
    expect(country).toHaveValue('ca')
    expect(country).not.toHaveAccessibleDescription()
  })

  it('focuses the first invalid field', () => {
    const { result } = renderHook(() => useFormFields({ content: '' }))
    const { form, input } = formWith('content')
    document.body.append(form)

    act(() => { result.current.validate(form, { content: 'Required' }) })

    expect(input).toHaveFocus()
    form.remove()
  })
})
